import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:blockchain_utils/blockchain_utils.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monvex/config/assets.dart';
import 'package:monvex/core/crypto/address_validation.dart';
import 'package:monvex/core/crypto/bytes.dart';
import 'package:monvex/core/crypto/eth_signer.dart';
import 'package:monvex/core/crypto/hd_wallet.dart';
import 'package:monvex/core/crypto/mnemonic.dart';
import 'package:monvex/core/crypto/rlp.dart';
import 'package:monvex/core/crypto/tron_tx.dart';

/// Vectors produced by the legacy TypeScript stack (ethers v6, @noble, @scure) with
/// `node tools/vectors/generate.mjs`. The Dart implementation must match them byte for byte.
final Map<String, dynamic> v = jsonDecode(
  File('test/fixtures/vectors.json').readAsStringSync(),
) as Map<String, dynamic>;

Map<String, dynamic> section(String name) => v[name] as Map<String, dynamic>;

void main() {
  final mnemonic = v['mnemonic'] as String;

  group('BIP-39 / BIP-32 derivation (paths must never change)', () {
    test('seed matches the reference implementation', () {
      final seed = Bip39SeedGenerator(Mnemonic.fromString(mnemonic)).generate();
      expect(bytesToHex(seed.toBytes()), v['seed']);
    });

    test('derivation paths are the legacy paths', () {
      expect(DerivationPaths.eth, section('eth')['path']);
      expect(DerivationPaths.tron, section('tron')['path']);
      expect(DerivationPaths.btcTestnet, section('btcTestnet')['path']);
      expect(DerivationPaths.btcMainnet, section('btcMainnet')['path']);
    });

    test('private keys and addresses match for every chain', () {
      final wallet = HdWallet.fromMnemonic(mnemonic);
      expect(
        bytesToHex(wallet.privateKey(Chain.eth)),
        section('eth')['privateKey'],
      );
      expect(
        bytesToHex(wallet.privateKey(Chain.tron)),
        section('tron')['privateKey'],
      );
      final a = wallet.addresses();
      expect(a.eth, section('eth')['address']);
      expect(a.eth, '0x9858EfFD232B4033E47d90003D41EC34EcaEda94');
      expect(a.tron, section('tron')['address']);
      expect(a.tron, 'TUEZSdKsoDHQMeZwihtdoBiN46zxhGWYdH');
      expect(a.btc, section('btcTestnet')['address']);
      final mainKey = wallet.privateKeyAt(DerivationPaths.btcMainnet);
      expect(
        btcAddressFromKey(mainKey, testnet: false),
        section('btcMainnet')['address'],
      );
      wallet.dispose();
      expect(() => wallet.privateKey(Chain.eth), throwsStateError);
    });

    test(
      'recovery is case- and whitespace-insensitive and gives the same wallet',
      () {
        final messy = '  ${mnemonic.toUpperCase().replaceAll(' ', ',\n ')}  ';
        expect(
          HdWallet.fromMnemonic(messy).addresses().eth,
          section('eth')['address'],
        );
      },
    );

    test('invalid phrases are refused', () {
      expect(() => HdWallet.fromMnemonic('abandon ' * 12), throwsArgumentError);
    });
  });

  group('mnemonic', () {
    test('creates valid 24-word phrases that differ', () {
      final a = createMnemonic();
      final b = createMnemonic();
      expect(splitWords(a), hasLength(24));
      expect(checkMnemonic(a), isA<MnemonicOk>());
      expect(a, isNot(b));
    });

    test('reports count, unknown word and checksum errors', () {
      expect((checkMnemonic('') as MnemonicInvalid).error, MnemonicError.empty);
      expect(
        (checkMnemonic('abandon about') as MnemonicInvalid).error,
        MnemonicError.count,
      );
      final word = checkMnemonic(
        mnemonic.replaceFirst('about', 'abuot'),
      ) as MnemonicInvalid;
      expect(word.error, MnemonicError.word);
      expect(word.index, 11);
      final sum = checkMnemonic(
        mnemonic.replaceFirst('about', 'abandon'),
      ) as MnemonicInvalid;
      expect(sum.error, MnemonicError.checksum);
    });

    test('suggestions and verification questions', () {
      expect(suggestWords('aba'), ['abandon']);
      expect(suggestWords('a'), isEmpty);
      final words = splitWords(createMnemonic());
      final qs = buildVerifyQuestions(words);
      expect(qs, hasLength(3));
      for (final q in qs) {
        expect(q.options, hasLength(3));
        expect(q.options, contains(words[q.index]));
        expect(q.options.where((o) => words.contains(o)), hasLength(1));
      }
      expect(
        qs.map((q) => q.index).toList(),
        orderedEquals([...qs.map((q) => q.index)]..sort()),
      );
    });
  });

  group('EIP-1559 signing', () {
    final t = section('ethTransaction');
    final key = hexToBytes(section('eth')['privateKey'] as String);

    test('RLP encodes the yellow paper examples', () {
      expect(
        bytesToHex(rlpEncode(Uint8List.fromList(utf8.encode('dog')))),
        '83646f67',
      );
      expect(bytesToHex(rlpEncode(<Object>[])), 'c0');
      expect(bytesToHex(rlpEncode(BigInt.zero)), '80');
      expect(bytesToHex(rlpEncode(15)), '0f');
      expect(bytesToHex(rlpEncode(1024)), '820400');
      final long = Uint8List.fromList(
        utf8.encode('Lorem ipsum dolor sit amet, consectetur adipisicing elit'),
      );
      expect(bytesToHex(rlpEncode(long)).substring(0, 4), 'b838');
    });

    test('signed transaction and hash match ethers v6 byte for byte', () {
      final tx = Eip1559Transaction(
        chainId: t['chainId'] as int,
        nonce: BigInt.from(t['nonce'] as int),
        maxPriorityFeePerGas: BigInt.parse(t['maxPriorityFeePerGas'] as String),
        maxFeePerGas: BigInt.parse(t['maxFeePerGas'] as String),
        gasLimit: BigInt.parse(t['gasLimit'] as String),
        to: t['to'] as String,
        value: BigInt.parse(t['value'] as String),
      );
      final signed = tx.sign(key);
      expect(signed.rawHex, t['signed']);
      expect(signed.hash, t['hash']);
    });

    test('personal_sign matches ethers v6', () {
      final p = section('personalSign');
      expect(
        bytesToHex(hashPersonalMessage(p['message'] as String), prefix: true),
        p['messageHash'],
      );
      expect(personalSign(key, p['message'] as String), p['signature']);
    });

    test('rejects malformed recipients and inverted fees', () {
      Eip1559Transaction build({
        String to = '0x5aAeb6053F3E94C9b9A09f33669435E7Ef1BeAed',
        int prio = 1,
      }) => Eip1559Transaction(
        chainId: 11155111,
        nonce: BigInt.zero,
        maxPriorityFeePerGas: BigInt.from(prio),
        maxFeePerGas: BigInt.from(2),
        gasLimit: BigInt.from(21000),
        to: to,
        value: BigInt.one,
      );
      expect(
        () => build(to: 'TUEZSdKsoDHQMeZwihtdoBiN46zxhGWYdH'),
        throwsArgumentError,
      );
      expect(() => build(prio: 3), throwsArgumentError);
    });
  });

  group('TRON signature', () {
    test('signTxId matches the legacy noble implementation', () {
      final s = section('tronSignature');
      final key = hexToBytes(section('tron')['privateKey'] as String);
      expect(signTronTxId(s['txId'] as String, key), s['signature']);
    });
  });

  group('address validation', () {
    test('Ethereum: EIP-55, lower case, typos and wrong network', () {
      const good = '0x5aAeb6053F3E94C9b9A09f33669435E7Ef1BeAed';
      expect((checkEthAddress(good) as AddressOk).address, good);
      expect((checkEthAddress(good.toLowerCase()) as AddressOk).address, good);
      expect(
        (checkEthAddress(
          good.replaceFirst('a', 'A', 3),
        ) as AddressInvalid).error,
        AddressError.checksum,
      );
      expect(
        (checkEthAddress('0x1234') as AddressInvalid).error,
        AddressError.format,
      );
      expect(
        (checkEthAddress(
          'TUEZSdKsoDHQMeZwihtdoBiN46zxhGWYdH',
        ) as AddressInvalid).error,
        AddressError.network,
      );
      expect(
        (checkEthAddress(' ') as AddressInvalid).error,
        AddressError.empty,
      );
    });

    test('TRON: base58check and wrong network', () {
      expect(
        checkTronAddress('TUEZSdKsoDHQMeZwihtdoBiN46zxhGWYdH'),
        isA<AddressOk>(),
      );
      expect(checkTronAddress(tronNileUsdtContract), isA<AddressOk>());
      expect(
        (checkTronAddress(
          'TUEZSdKsoDHQMeZwihtdoBiN46zxhGWYdJ',
        ) as AddressInvalid).error,
        AddressError.checksum,
      );
      expect(
        (checkTronAddress(
          '0x9858EfFD232B4033E47d90003D41EC34EcaEda94',
        ) as AddressInvalid).error,
        AddressError.network,
      );
    });

    test('Bitcoin: testnet only, bech32 checksum', () {
      final tb = section('btcTestnet')['address'] as String;
      expect(
        (checkBtcTestnetAddress(tb.toUpperCase()) as AddressOk).address,
        tb,
      );
      expect(
        checkBtcTestnetAddress(
          'tb1pqqqqp399et2xygdj5xreqhjjvcmzhxw4aywxecjdzew6hylgvsesf3hn0c',
        ),
        isA<AddressOk>(),
      );
      expect(
        (checkBtcTestnetAddress(
          '${tb.substring(0, tb.length - 1)}x',
        ) as AddressInvalid).error,
        AddressError.checksum,
      );
      expect(
        (checkBtcTestnetAddress(
          section('btcMainnet')['address'] as String,
        ) as AddressInvalid).error,
        AddressError.network,
      );
      expect(
        (checkBtcTestnetAddress(
          '1A1zP1eP5QGefi2DMPTfTL5SLmv7DivfNa',
        ) as AddressInvalid).error,
        AddressError.network,
      );
    });

    test('lookalike detection (address poisoning)', () {
      const known = '0x5aAeb6053F3E94C9b9A09f33669435E7Ef1BeAed';
      const fake = '0x5aAe00000000000000000000000000000000BeAed';
      expect(
        isLookalike(Chain.eth, fake.replaceFirst('BeAed', 'eAed'), known),
        isTrue,
      );
      expect(isLookalike(Chain.eth, known.toLowerCase(), known), isFalse);
      expect(
        findLookalike(Chain.eth, '0x9858EfFD232B4033E47d90003D41EC34EcaEda94', [
          known,
        ]),
        isNull,
      );
    });
  });
}
