import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:blockchain_utils/blockchain_utils.dart';

import '../../config/constants.dart';
import '../crypto/bytes.dart';
import '../crypto/hd_wallet.dart';
import '../crypto/mnemonic.dart';
import 'pin_policy.dart';
import 'secure_store.dart';

/// Where the recovery phrase lives on the device.
///
/// * KEK = scrypt(PIN, 16-byte random salt, N=2^14, r=8, p=1, 32 bytes).
/// * The phrase is encrypted with AES-256-GCM (12-byte random nonce, fixed associated data) and the
///   envelope is stored in [SecureStore] (Keychain / Keystore-backed storage).
/// * A failed GCM tag means a wrong PIN. Wrong PINs are counted and lock the vault (5 → 1 min,
///   10 → 15 min), as in the legacy app.
/// * The plaintext phrase is decrypted only for the action that needs it and is not kept.
/// * Optional biometrics store the KEK itself in [SecureStore], released after a local_auth prompt.
///   That is an app-level gate, not a keystore-enforced biometric binding.
///
/// Legacy wallets stored the phrase unencrypted (`vault.mnemonic.v1`); this vault never reads that
/// key, so there is no silent migration path from the Expo app on the same device.
class Vault {
  Vault(
    this._store, {
    DateTime Function()? clock,
    this.kdf = KdfParams.standard,
  }) : _clock = clock ?? DateTime.now;

  final SecureStore _store;
  final DateTime Function() _clock;

  /// Parameters for new envelopes. Existing envelopes keep the parameters they were sealed with.
  final KdfParams kdf;

  static const _kEnvelope = 'monvex.vault.v1';
  static const _kAddresses = 'monvex.addresses.v1';
  static const _kAttempts = 'monvex.pin.attempts.v1';
  static const _kLockUntil = 'monvex.pin.lockUntil.v1';
  static const _kBioKek = 'monvex.bio.kek.v1';
  static final _aad = utf8.encode('monvex.vault.v1');

  Future<bool> hasWallet() async => await _store.read(_kEnvelope) != null;

  Future<WalletAddresses?> addresses() async {
    final raw = await _store.read(_kAddresses);
    return raw == null
        ? null
        : WalletAddresses.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  /// Encrypts [mnemonic] under [pin] and stores it with the derived public addresses.
  Future<WalletAddresses> create({
    required String mnemonic,
    required String pin,
  }) async {
    if (isWeakPin(pin)) throw ArgumentError('Weak PIN');
    final check = checkMnemonic(mnemonic);
    if (check is! MnemonicOk) throw ArgumentError('Invalid recovery phrase');
    final normalized = check.words.join(' ');
    final wallet = HdWallet.fromMnemonic(normalized);
    final addresses = wallet.addresses();
    wallet.dispose();

    final salt = secureRandomBytes(16);
    final kek = await _deriveKek(pin, salt, kdf);
    await _store.write(_kEnvelope, _seal(kek, salt, normalized));
    wipe(kek);
    await _store.write(_kAddresses, addresses.encode());
    await _resetAttempts();
    await _store.delete(_kBioKek);
    return addresses;
  }

  Future<PinLockState> lockState() async {
    final attempts = int.tryParse(await _store.read(_kAttempts) ?? '') ?? 0;
    final until = int.tryParse(await _store.read(_kLockUntil) ?? '');
    final lockedUntil = until == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(until);
    return PinLockState(
      attempts,
      lockedUntil != null && lockedUntil.isAfter(_clock()) ? lockedUntil : null,
    );
  }

  /// Decrypts the phrase with [pin] and passes it to [use]. The phrase is not returned or kept.
  Future<VaultResult<T>> withMnemonic<T>(
    String pin,
    Future<T> Function(String mnemonic) use,
  ) async {
    final state = await lockState();
    if (state.lockedUntil != null) return VaultLocked(state.lockedUntil!);
    final envelope = await _envelope();
    final kek = isWellFormedPin(pin)
        ? await _deriveKek(pin, envelope.salt, envelope.kdf)
        : null;
    final plain = kek == null ? null : _open(kek, envelope);
    if (kek != null) wipe(kek);
    if (plain == null) return _registerFailure(state.attempts);
    await _resetAttempts();
    return VaultOk(await _consume(plain, use));
  }

  /// Same as [withMnemonic] after a successful biometric prompt (checked by the caller).
  Future<VaultResult<T>> withMnemonicBiometric<T>(
    Future<T> Function(String mnemonic) use,
  ) async {
    final state = await lockState();
    if (state.lockedUntil != null) return VaultLocked(state.lockedUntil!);
    final stored = await _store.read(_kBioKek);
    if (stored == null) return const VaultBiometricUnavailable();
    final kek = base64Decode(stored);
    final plain = _open(kek, await _envelope());
    wipe(kek);
    if (plain == null) {
      await _store.delete(_kBioKek);
      return const VaultBiometricUnavailable();
    }
    return VaultOk(await _consume(plain, use));
  }

  Future<VaultResult<void>> verifyPin(String pin) =>
      withMnemonic(pin, (_) async {});

  Future<VaultResult<void>> changePin(String currentPin, String newPin) async {
    if (isWeakPin(newPin)) throw ArgumentError('Weak PIN');
    return withMnemonic(currentPin, (mnemonic) async {
      final salt = secureRandomBytes(16);
      final kek = await _deriveKek(newPin, salt, kdf);
      await _store.write(_kEnvelope, _seal(kek, salt, mnemonic));
      if (await biometricsEnabled()) {
        await _store.write(_kBioKek, base64Encode(kek));
      }
      wipe(kek);
    });
  }

  Future<bool> biometricsEnabled() async => await _store.read(_kBioKek) != null;

  /// Stores the KEK for biometric unlock. Requires the PIN so the KEK can be derived.
  Future<VaultResult<void>> enableBiometrics(String pin) async {
    final state = await lockState();
    if (state.lockedUntil != null) return VaultLocked(state.lockedUntil!);
    final envelope = await _envelope();
    final kek = await _deriveKek(pin, envelope.salt, envelope.kdf);
    final plain = _open(kek, envelope);
    if (plain == null) {
      wipe(kek);
      return _registerFailure(state.attempts);
    }
    wipe(plain);
    await _resetAttempts();
    await _store.write(_kBioKek, base64Encode(kek));
    wipe(kek);
    return const VaultOk(null);
  }

  Future<void> disableBiometrics() => _store.delete(_kBioKek);

  /// Removes the wallet from this device. Only the recovery phrase can restore it afterwards.
  Future<void> erase() async {
    for (final k in [
      _kEnvelope,
      _kAddresses,
      _kAttempts,
      _kLockUntil,
      _kBioKek,
    ]) {
      await _store.delete(k);
    }
  }

  Future<VaultResult<T>> _registerFailure<T>(int previous) async {
    final attempts = previous + 1;
    await _store.write(_kAttempts, '$attempts');
    final lock = lockoutFor(attempts);
    final until = lock == null ? null : _clock().add(lock);
    if (until != null) {
      await _store.write(_kLockUntil, '${until.millisecondsSinceEpoch}');
    }
    return VaultWrongPin(attempts: attempts, lockedUntil: until);
  }

  Future<void> _resetAttempts() async {
    await _store.delete(_kAttempts);
    await _store.delete(_kLockUntil);
  }

  Future<T> _consume<T>(Uint8List plain, Future<T> Function(String) use) async {
    try {
      return await use(utf8.decode(plain));
    } finally {
      wipe(plain);
    }
  }

  Future<_Envelope> _envelope() async {
    final raw = await _store.read(_kEnvelope);
    if (raw == null) throw StateError('No wallet on this device');
    return _Envelope.decode(raw);
  }

  String _seal(Uint8List kek, Uint8List salt, String mnemonic) {
    final nonce = secureRandomBytes(12);
    final plain = Uint8List.fromList(utf8.encode(mnemonic));
    final sealed = GCM(AES(kek)).encrypt(nonce, plain, associatedData: _aad);
    wipe(plain);
    return _Envelope(kdf, salt, nonce, Uint8List.fromList(sealed)).encode();
  }

  /// Null when the GCM tag does not verify (wrong key or corrupted data).
  Uint8List? _open(Uint8List kek, _Envelope e) {
    try {
      final plain = GCM(AES(kek))
          .decrypt(e.nonce, e.sealed, associatedData: _aad);
      return plain == null ? null : Uint8List.fromList(plain);
    } catch (_) {
      return null;
    }
  }
}

class KdfParams {
  const KdfParams(this.n, this.r, this.p);
  static const standard = KdfParams(
    SecurityConfig.scryptN,
    SecurityConfig.scryptR,
    SecurityConfig.scryptP,
  );

  final int n;
  final int r;
  final int p;
}

/// scrypt in a background isolate so the UI keeps drawing while the key is derived.
Future<Uint8List> _deriveKek(String pin, Uint8List salt, KdfParams kdf) =>
    Isolate.run(() => deriveKekSync(pin, salt, kdf));

Uint8List deriveKekSync(String pin, List<int> salt, KdfParams kdf) =>
    Uint8List.fromList(
      QuickCrypto.scryptDerive(
        utf8.encode(pin),
        salt,
        n: kdf.n,
        r: kdf.r,
        p: kdf.p,
        dkLen: SecurityConfig.keyLength,
      ),
    );

class _Envelope {
  const _Envelope(this.kdf, this.salt, this.nonce, this.sealed);

  factory _Envelope.decode(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    if (j['v'] != 1 || j['alg'] != 'scrypt+aes-256-gcm') {
      throw const FormatException('Unknown vault format');
    }
    return _Envelope(
      KdfParams(j['n'] as int, j['r'] as int, j['p'] as int),
      base64Decode(j['salt'] as String),
      base64Decode(j['nonce'] as String),
      base64Decode(j['ct'] as String),
    );
  }

  final KdfParams kdf;
  final Uint8List salt;
  final Uint8List nonce;
  final Uint8List sealed;

  String encode() => jsonEncode({
    'v': 1,
    'alg': 'scrypt+aes-256-gcm',
    'n': kdf.n,
    'r': kdf.r,
    'p': kdf.p,
    'salt': base64Encode(salt),
    'nonce': base64Encode(nonce),
    'ct': base64Encode(sealed),
  });
}

class PinLockState {
  const PinLockState(this.attempts, this.lockedUntil);
  final int attempts;
  final DateTime? lockedUntil;
}

sealed class VaultResult<T> {
  const VaultResult();
}

class VaultOk<T> extends VaultResult<T> {
  const VaultOk(this.value);
  final T value;
}

class VaultWrongPin<T> extends VaultResult<T> {
  const VaultWrongPin({required this.attempts, this.lockedUntil});
  final int attempts;
  final DateTime? lockedUntil;
}

class VaultLocked<T> extends VaultResult<T> {
  const VaultLocked(this.until);
  final DateTime until;
}

class VaultBiometricUnavailable<T> extends VaultResult<T> {
  const VaultBiometricUnavailable();
}
