import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:monvex/core/crypto/bytes.dart';
import 'package:monvex/core/security/pin_policy.dart';
import 'package:monvex/core/security/secure_store.dart';
import 'package:monvex/core/security/vault.dart';

const phrase =
    'abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon about';

void main() {
  late MemorySecureStore store;
  late DateTime now;
  // Cheap scrypt parameters keep tests fast; production parameters are checked separately below.
  Vault vault() =>
      Vault(store, clock: () => now, kdf: const KdfParams(1 << 10, 8, 1));

  setUp(() {
    store = MemorySecureStore();
    now = DateTime.utc(2026, 12, 18, 12);
  });

  test('PIN KDF matches the reference scrypt (N=2^14, r=8, p=1)', () {
    final v =
        (jsonDecode(File('test/fixtures/vectors.json').readAsStringSync())
                as Map<String, dynamic>)['pinKdf']
            as Map<String, dynamic>;
    final key = deriveKekSync(
      v['pin'] as String,
      hexToBytes(v['salt'] as String),
      KdfParams.standard,
    );
    expect(bytesToHex(key), v['key']);
  });

  test('weak PIN rules', () {
    for (final pin in [
      '000000',
      '123456',
      '987654',
      '123123',
      '12345',
      'abcdef',
    ]) {
      expect(isWeakPin(pin), isTrue, reason: pin);
    }
    expect(isWeakPin('483915'), isFalse);
    expect(attemptsBeforeLock(0), 5);
    expect(attemptsBeforeLock(5), 0);
    expect(lockoutFor(4), isNull);
    expect(lockoutFor(5), const Duration(minutes: 1));
    expect(lockoutFor(12), const Duration(minutes: 15));
  });

  test('create stores only ciphertext and the public addresses', () async {
    final v = vault();
    final addresses = await v.create(
      mnemonic: phrase.toUpperCase(),
      pin: '483915',
    );
    expect(addresses.eth, '0x9858EfFD232B4033E47d90003D41EC34EcaEda94');
    expect(await v.hasWallet(), isTrue);
    expect((await v.addresses())!.tron, 'TUEZSdKsoDHQMeZwihtdoBiN46zxhGWYdH');
    final everything = store.values.values.join('\n');
    expect(everything, isNot(contains('abandon')));
    expect(everything, isNot(contains('483915')));
    final envelope =
        jsonDecode(store.values['monvex.vault.v1']!) as Map<String, dynamic>;
    expect(envelope['alg'], 'scrypt+aes-256-gcm');
    expect(base64Decode(envelope['salt'] as String), hasLength(16));
    expect(base64Decode(envelope['nonce'] as String), hasLength(12));
  });

  test('refuses weak PINs and invalid phrases', () async {
    expect(
      () => vault().create(mnemonic: phrase, pin: '123456'),
      throwsArgumentError,
    );
    expect(
      () => vault().create(mnemonic: 'abandon about', pin: '483915'),
      throwsArgumentError,
    );
  });

  test('right PIN decrypts, wrong PIN counts and locks out', () async {
    final v = vault();
    await v.create(mnemonic: phrase, pin: '483915');
    final ok = await v.withMnemonic('483915', (m) async => m);
    expect((ok as VaultOk<String>).value, phrase);

    for (var i = 1; i <= 4; i++) {
      final r = await v.verifyPin('111999');
      expect(r, isA<VaultWrongPin<void>>());
      expect((r as VaultWrongPin<void>).lockedUntil, isNull);
    }
    final fifth = await v.verifyPin('111999') as VaultWrongPin<void>;
    expect(fifth.attempts, 5);
    expect(fifth.lockedUntil, now.add(const Duration(minutes: 1)));
    expect(
      await v.verifyPin('483915'),
      isA<VaultLocked<void>>(),
      reason: 'right PIN is refused while locked',
    );

    now = now.add(const Duration(minutes: 2));
    expect(await v.verifyPin('483915'), isA<VaultOk<void>>());
    expect((await v.lockState()).attempts, 0);
  });

  test('a malformed PIN is a wrong PIN, not a crash', () async {
    final v = vault();
    await v.create(mnemonic: phrase, pin: '483915');
    expect(await v.verifyPin('12'), isA<VaultWrongPin<void>>());
  });

  test('change PIN re-encrypts with a new salt', () async {
    final v = vault();
    await v.create(mnemonic: phrase, pin: '483915');
    final before = store.values['monvex.vault.v1'];
    expect(await v.changePin('483915', '590261'), isA<VaultOk<void>>());
    expect(store.values['monvex.vault.v1'], isNot(before));
    expect(await v.verifyPin('483915'), isA<VaultWrongPin<void>>());
    expect(await v.verifyPin('590261'), isA<VaultOk<void>>());
  });

  test(
    'biometric key unlocks, follows PIN changes and is dropped when disabled',
    () async {
      final v = vault();
      await v.create(mnemonic: phrase, pin: '483915');
      expect(
        await v.withMnemonicBiometric((m) async => m),
        isA<VaultBiometricUnavailable<String>>(),
      );
      expect(await v.enableBiometrics('000001'), isA<VaultWrongPin<void>>());
      expect(await v.enableBiometrics('483915'), isA<VaultOk<void>>());
      expect(
        ((await v.withMnemonicBiometric(
          (m) async => m,
        )) as VaultOk<String>).value,
        phrase,
      );
      await v.changePin('483915', '590261');
      expect(
        ((await v.withMnemonicBiometric(
          (m) async => m,
        )) as VaultOk<String>).value,
        phrase,
      );
      await v.disableBiometrics();
      expect(await v.biometricsEnabled(), isFalse);
    },
  );

  test('tampered ciphertext is rejected', () async {
    final v = vault();
    await v.create(mnemonic: phrase, pin: '483915');
    final env =
        jsonDecode(store.values['monvex.vault.v1']!) as Map<String, dynamic>;
    final ct = base64Decode(env['ct'] as String);
    ct[0] ^= 1;
    env['ct'] = base64Encode(ct);
    store.values['monvex.vault.v1'] = jsonEncode(env);
    expect(await v.verifyPin('483915'), isA<VaultWrongPin<void>>());
  });

  test('erase removes everything', () async {
    final v = vault();
    await v.create(mnemonic: phrase, pin: '483915');
    await v.enableBiometrics('483915');
    await v.erase();
    expect(store.values, isEmpty);
    expect(await v.hasWallet(), isFalse);
  });
}
