import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monvex/app/app.dart';
import 'package:monvex/app/router.dart';
import 'package:monvex/config/assets.dart';
import 'package:monvex/core/chain/models.dart';
import 'package:monvex/core/crypto/amount.dart';
import 'package:monvex/core/demo/demo_ledger.dart';

import 'support/harness.dart';

/// Renders every screen of an unlocked DEMO wallet with balances and history, in a long-text
/// language (Russian) and a right-to-left one (Arabic). Any overflow or build error fails the test.
/// The QR scanner is left out: the camera plugin has no test implementation.
void main() {
  for (final locale in ['en', 'ru', 'ar']) {
    testWidgets('every screen renders without layout errors ($locale)', (
      tester,
    ) async {
      final h = Harness(locale: locale);
      late String txHash;
      await tester.runAsync(() async {
        await h.vault.create(mnemonic: phrase, pin: pin);
        final ledger = DemoLedger(h.kv);
        await ledger.ramp(
          TxKind.buy,
          AssetId.trxNile,
          tronAddress,
          toBaseUnits('250', 6),
        );
        await ledger.ramp(
          TxKind.buy,
          AssetId.usdtNile,
          tronAddress,
          toBaseUnits('1200.5', 6),
        );
        await ledger.ramp(
          TxKind.buy,
          AssetId.ethSepolia,
          ethAddress,
          toBaseUnits('0.75', 18),
        );
        txHash = ledger.history(AssetId.trxNile, tronAddress).first.hash;
      });
      await h.pump(tester);
      await enterPin(tester, pin);
      await settle(tester, rounds: 12);

      final router = ProviderScope.containerOf(
        tester.element(find.byType(MonvexApp)),
      ).read(routerProvider);
      final routes = [
        '/wallet',
        '/portfolio',
        '/history',
        '/settings',
        '/settings/account',
        '/settings/currency',
        '/settings/language',
        '/settings/mode',
        '/settings/security',
        '/settings/security/pin',
        '/settings/phrase',
        '/settings/delete',
        '/notifications',
        '/asset/trx-nile',
        '/asset/btc-testnet',
        '/tx/trx-nile/$txHash',
        '/send',
        '/send?asset=usdt-nile&to=$otherTron&amount=12.5',
        '/send?asset=btc-testnet',
        '/receive',
        '/receive?asset=eth-sepolia',
        '/swap',
        '/buy',
        '/sell',
      ];
      for (final r in routes) {
        router.go(r);
        await settle(tester, rounds: 4);
        expect(tester.takeException(), isNull, reason: '$r ($locale)');
      }
      await h.dispose(tester);
    });
  }
}
