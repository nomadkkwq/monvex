import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:blockchain_utils/blockchain_utils.dart';

import '../../config/constants.dart';
import '../crypto/bytes.dart';
import '../crypto/hd_wallet.dart';
import '../crypto/key_derivation.dart';
import '../crypto/mnemonic.dart';
import 'pin_policy.dart';
import 'secure_store.dart';

/// Where the recovery phrase lives on the device.
///
/// * KEK = scrypt(PIN, 16-byte random salt, N=2^14, r=8, p=1, 32 bytes).
/// * The phrase is encrypted with AES-256-GCM (12-byte random nonce, fixed associated data) and the
///   envelope is stored in [SecureStore] (Keychain / Keystore-backed storage).
/// * A failed GCM tag means a wrong PIN. An attempt is counted before the key is derived and
///   cleared on success, so closing the app does not give free guesses. Attempts run one at a time.
/// * Wrong PINs lock the vault for longer and longer (see [SecurityConfig.lockouts]).
/// * The plaintext phrase is decrypted only for the action that needs it and is not kept.
/// * Optional biometrics store the KEK in [BiometricKeyStore]. The operating system releases it only
///   after a biometric match; the PIN always keeps working.
///
/// Legacy wallets stored the phrase unencrypted (`vault.mnemonic.v1`); this vault never reads that
/// key, so there is no silent migration path from the Expo app on the same device.
class Vault {
  Vault(
    this._store,
    this._bio, {
    DateTime Function()? clock,
    Duration Function()? uptime,
    this.kdf = KdfParams.standard,
  }) : _clock = clock ?? DateTime.now,
       _uptime = uptime ?? _processUptime;

  final SecureStore _store;
  final BiometricKeyStore _bio;
  final DateTime Function() _clock;

  /// Cannot be changed from the phone's settings, unlike the wall clock. Restarts with the app.
  final Duration Function() _uptime;

  static final _stopwatch = Stopwatch()..start();
  static Duration _processUptime() => _stopwatch.elapsed;

  Future<void> _queue = Future.value();

  /// While this process lives, a lock also has to run out on [_uptime].
  Duration? _uptimeLock;

  /// Parameters for new envelopes. Existing envelopes keep the parameters they were sealed with.
  final KdfParams kdf;

  static const _kEnvelope = 'monvex.vault.v1';
  static const _kAddresses = 'monvex.addresses.v1';
  static const _kAttempts = 'monvex.pin.attempts.v1';
  static const _kLockUntil = 'monvex.pin.lockUntil.v1';
  static const _kLockFrom = 'monvex.pin.lockFrom.v1';
  static const _kBioOn = 'monvex.bio.on.v2';

  /// Earlier builds kept the biometric key in ordinary storage. It is deleted on start-up.
  static const _kOldBioKek = 'monvex.bio.kek.v1';
  static final _aad = utf8.encode('monvex.vault.v1');

  /// Runs PIN and key operations one after another, so parallel guesses cannot share one count.
  Future<R> _serial<R>(Future<R> Function() run) {
    final result = _queue.then((_) => run());
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<bool> hasWallet() async {
    if (await _store.read(_kOldBioKek) != null) {
      await _store.delete(_kOldBioKek);
    }
    return await _store.read(_kEnvelope) != null;
  }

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
    final addresses = await deriveAddresses(normalized);

    final salt = secureRandomBytes(16);
    final kek = await _deriveKek(pin, salt, kdf);
    await _store.write(_kEnvelope, _seal(kek, salt, normalized));
    wipe(kek);
    await _store.write(_kAddresses, addresses.encode());
    await _resetAttempts();
    await disableBiometrics();
    return addresses;
  }

  Future<PinLockState> lockState() async {
    final attempts = int.tryParse(await _store.read(_kAttempts) ?? '') ?? 0;
    final until = int.tryParse(await _store.read(_kLockUntil) ?? '');
    final from = int.tryParse(await _store.read(_kLockFrom) ?? '');
    final now = _clock();
    DateTime? lockedUntil;
    if (until != null) {
      lockedUntil = DateTime.fromMillisecondsSinceEpoch(until);
      if (from != null && now.millisecondsSinceEpoch < from) {
        // The clock was moved back: start the same lock again from the new time.
        lockedUntil = await _lock(Duration(milliseconds: until - from));
      }
    }
    final uptimeLock = _uptimeLock;
    if (uptimeLock != null) {
      final left = uptimeLock - _uptime();
      if (left > Duration.zero) {
        final byUptime = now.add(left);
        if (lockedUntil == null || byUptime.isAfter(lockedUntil)) {
          lockedUntil = byUptime;
        }
      }
    }
    return PinLockState(
      attempts,
      lockedUntil != null && lockedUntil.isAfter(now) ? lockedUntil : null,
    );
  }

  Future<DateTime> _lock(Duration duration) async {
    final now = _clock();
    final until = now.add(duration);
    _uptimeLock = _uptime() + duration;
    await _store.write(_kLockFrom, '${now.millisecondsSinceEpoch}');
    await _store.write(_kLockUntil, '${until.millisecondsSinceEpoch}');
    return until;
  }

  /// Decrypts the phrase with [pin] and passes it to [use]. The phrase is not returned or kept.
  Future<VaultResult<T>> withMnemonic<T>(
    String pin,
    Future<T> Function(String mnemonic) use,
  ) async {
    final opened = await _serial(() => _openWithPin(pin));
    return switch (opened) {
      VaultOk(:final value) => VaultOk(await _consume(value.plain, use)),
      VaultWrongPin(:final attempts, :final lockedUntil) => VaultWrongPin(
        attempts: attempts,
        lockedUntil: lockedUntil,
      ),
      VaultLocked(:final until) => VaultLocked(until),
      VaultBiometricUnavailable() => const VaultBiometricUnavailable(),
    };
  }

  /// On success the caller owns the plaintext and, with [keepKey], the key; both must be wiped.
  Future<VaultResult<({Uint8List plain, Uint8List? kek})>> _openWithPin(
    String pin, {
    bool keepKey = false,
  }) async {
    final state = await lockState();
    if (state.lockedUntil != null) return VaultLocked(state.lockedUntil!);
    final envelope = await _envelope();
    // Counted first: closing the app during the derivation must not hide the attempt.
    final attempts = state.attempts + 1;
    await _store.write(_kAttempts, '$attempts');
    final kek = isWellFormedPin(pin)
        ? await _deriveKek(pin, envelope.salt, envelope.kdf)
        : null;
    final plain = kek == null ? null : _open(kek, envelope);
    if (plain == null) {
      if (kek != null) wipe(kek);
      final lock = lockoutFor(attempts);
      return VaultWrongPin(
        attempts: attempts,
        lockedUntil: lock == null ? null : await _lock(lock),
      );
    }
    await _resetAttempts();
    if (!keepKey) wipe(kek!);
    return VaultOk((plain: plain, kek: keepKey ? kek : null));
  }

  /// Same as [withMnemonic], with the key released by the system's biometric prompt.
  Future<VaultResult<T>> withMnemonicBiometric<T>(
    Future<T> Function(String mnemonic) use,
  ) async {
    final state = await lockState();
    if (state.lockedUntil != null) return VaultLocked(state.lockedUntil!);
    if (!await biometricsEnabled()) return const VaultBiometricUnavailable();
    final String? stored;
    try {
      stored = await _bio.read();
    } on BiometricKeyException catch (e) {
      if (e.invalidated) await disableBiometrics();
      return const VaultBiometricUnavailable();
    }
    Uint8List? plain;
    if (stored != null) {
      final kek = base64Decode(stored);
      plain = _open(kek, await _envelope());
      wipe(kek);
    }
    if (plain == null) {
      await disableBiometrics();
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
        // The old key no longer opens the vault. If the user refuses the prompt, biometrics go off.
        if (!await _storeBiometricKey(kek)) await disableBiometrics();
      }
      wipe(kek);
    });
  }

  Future<bool> biometricsEnabled() async => await _store.read(_kBioOn) != null;

  /// Stores the KEK for biometric unlock. Requires the PIN so the KEK can be derived.
  Future<VaultResult<void>> enableBiometrics(String pin) => _serial(() async {
    final opened = await _openWithPin(pin, keepKey: true);
    switch (opened) {
      case VaultOk(:final value):
        wipe(value.plain);
        final stored = await _storeBiometricKey(value.kek!);
        wipe(value.kek!);
        if (!stored) return const VaultBiometricUnavailable();
        await _store.write(_kBioOn, '1');
        return const VaultOk(null);
      case VaultWrongPin(:final attempts, :final lockedUntil):
        return VaultWrongPin(attempts: attempts, lockedUntil: lockedUntil);
      case VaultLocked(:final until):
        return VaultLocked(until);
      case VaultBiometricUnavailable():
        return const VaultBiometricUnavailable();
    }
  });

  Future<bool> _storeBiometricKey(Uint8List kek) async {
    try {
      await _bio.write(base64Encode(kek));
      return true;
    } on BiometricKeyException {
      return false;
    }
  }

  Future<void> disableBiometrics() async {
    await _store.delete(_kBioOn);
    try {
      await _bio.delete();
    } on BiometricKeyException {
      // Without the marker the key is never used, and it cannot be read without a match.
    }
  }

  /// Removes the wallet from this device. Only the recovery phrase can restore it afterwards.
  Future<void> erase() async {
    await disableBiometrics();
    for (final k in [
      _kEnvelope,
      _kAddresses,
      _kAttempts,
      _kLockUntil,
      _kLockFrom,
      _kOldBioKek,
    ]) {
      await _store.delete(k);
    }
    _uptimeLock = null;
  }

  Future<void> _resetAttempts() async {
    await _store.delete(_kAttempts);
    await _store.delete(_kLockUntil);
    await _store.delete(_kLockFrom);
    _uptimeLock = null;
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
