import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:monvex/config/assets.dart';
import 'package:monvex/core/chain/models.dart';
import 'package:monvex/core/crypto/amount.dart';
import 'package:monvex/core/demo/demo_ledger.dart';
import 'package:monvex/core/security/pin_policy.dart';

import 'support/harness.dart';

void main() {
  testWidgets(
    'import a wallet: phrase, PIN, dashboard; the phrase is stored encrypted only',
    (tester) async {
      final h = Harness();
      await h.pump(tester);
      expect(find.text(l.welcomeImport), findsOneWidget);

      await tapText(tester, l.welcomeImport);
      await tester.enterText(find.byType(TextField), phrase);
      await tester.pump();
      await tapText(tester, l.commonContinue);
      expect(find.text(l.pinSetTitle), findsOneWidget);

      await enterPin(tester, '123456');
      await tester.pump();
      expect(
        find.text(l.pinWeak),
        findsOneWidget,
        reason: 'sequential PINs are refused',
      );

      await enterPin(tester, pin);
      await tester.pump();
      expect(find.text(l.pinConfirmTitle), findsOneWidget);
      await enterPin(tester, pin);
      await settleUntil(
        tester,
        () => find.text(l.homeAssets).evaluate().isNotEmpty,
      );

      expect(find.text(l.homeAssets), findsOneWidget);
      expect(
        find.text(l.demoBanner),
        findsOneWidget,
        reason: 'demo balances are always labelled',
      );

      final addresses = await tester.runAsync(h.vault.addresses);
      expect(addresses!.eth, ethAddress);
      expect(addresses.tron, tronAddress);
      expect(h.store.values.values.any((v) => v.contains('abandon')), isFalse);
      expect(h.kv.values.values.any((v) => v.contains('abandon')), isFalse);
      await h.dispose(tester);
    },
  );

  testWidgets(
    'unlock: a wrong PIN is counted, the right one opens the wallet',
    (tester) async {
      final h = Harness();
      await tester.runAsync(() => h.vault.create(mnemonic: phrase, pin: pin));
      await h.pump(tester);
      expect(find.text(l.unlockTitle), findsOneWidget);

      await enterPin(tester, '246802');
      await settle(tester);
      expect(find.text(l.pinWrong(attemptsBeforeLock(1))), findsOneWidget);

      await enterPin(tester, pin);
      await settle(tester, rounds: 12);
      expect(find.text(l.homeAssets), findsOneWidget);

      await tapText(tester, l.homeReceive);
      await tapText(tester, 'TRX · TRON');
      expect(find.text(tronAddress), findsOneWidget);
      await h.dispose(tester);
    },
  );

  testWidgets(
    'DEMO send: confirm sheet, PIN, signed with the derived key, balance moves',
    (tester) async {
      final h = Harness();
      await tester.runAsync(() async {
        await h.vault.create(mnemonic: phrase, pin: pin);
        await DemoLedger(
          h.kv,
        ).ramp(TxKind.buy, AssetId.trxNile, tronAddress, toBaseUnits('100', 6));
      });
      await h.pump(tester);
      await enterPin(tester, pin);
      await settle(tester, rounds: 12);

      await tapText(tester, l.homeSend);
      await tapText(tester, 'TRX · TRON');
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), otherTron);
      await tester.enterText(fields.at(1), '10');
      await tester.pump(const Duration(milliseconds: 700));
      await settle(tester);

      await tapText(tester, l.commonContinue);
      expect(find.text(l.confirmTitle), findsWidgets);
      await tester.tap(find.widgetWithText(FilledButton, l.confirmConfirm));
      await settle(tester);
      expect(find.text(l.pinEnterTitle), findsOneWidget);
      await enterPin(tester, pin);
      await settleUntil(
        tester,
        () => find.text(l.resultSent).evaluate().isNotEmpty,
      );
      expect(find.text(l.resultSent), findsOneWidget);
      final ledger = DemoLedger(h.kv);
      expect(ledger.balance(AssetId.trxNile, otherTron), toBaseUnits('10', 6));
      expect(
        ledger.balance(AssetId.trxNile, tronAddress) < toBaseUnits('90', 6),
        isTrue,
        reason: 'fee charged',
      );
      await h.dispose(tester);
    },
  );

  testWidgets(
    'TESTNET: swap is NOT_CONFIGURED, never simulated as a real trade',
    (tester) async {
      final h = Harness(mode: 'TESTNET');
      await tester.runAsync(() => h.vault.create(mnemonic: phrase, pin: pin));
      await h.pump(tester);
      await enterPin(tester, pin);
      await settle(tester, rounds: 12);

      expect(find.text(l.commonTestnetBanner), findsOneWidget);
      await tapText(tester, l.homeSwap);
      expect(find.textContaining('NOT_CONFIGURED'), findsOneWidget);
      await h.dispose(tester);
    },
  );
}
