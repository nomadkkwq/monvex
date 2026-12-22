// Draws screens of the real app to PNG files, to look at the design without a phone:
//   flutter test benchmark/render_screens_test.dart
// Files go to build/screens. Market data here is made up; it is never shipped.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:monvex/app/app.dart';
import 'package:monvex/config/assets.dart';
import 'package:monvex/core/chain/models.dart';
import 'package:monvex/core/crypto/amount.dart';
import 'package:monvex/core/demo/demo_ledger.dart';

import '../test/support/harness.dart';

Future<void> _fonts() async {
  final root = Platform.environment['FLUTTER_ROOT'] ?? 'C:/Users/user/flutter';
  final dir = '$root/bin/cache/artifacts/material_fonts';
  Future<ByteData> file(String n) async =>
      ByteData.sublistView(await File('$dir/$n').readAsBytes());
  final text = FontLoader('Roboto');
  for (final n in ['regular', 'medium', 'bold', 'black']) {
    text.addFont(file('roboto-$n.ttf'));
  }
  await text.load();
  await (FontLoader(
    'MaterialIcons',
  )..addFont(file('materialicons-regular.otf'))).load();
}

void main() {
  testWidgets('render', (tester) async {
    await tester.runAsync(_fonts);
    final locale = Platform.environment['SCREEN_LOCALE'] ?? 'ru';
    final h = Harness(locale: locale, api: marketApi());
    late String hash;
    await tester.runAsync(() async {
      await h.vault.create(mnemonic: phrase, pin: pin);
      final ledger = DemoLedger(h.kv);
      await ledger.ramp(
        TxKind.buy,
        AssetId.usdtNile,
        tronAddress,
        toBaseUnits('1200.5', 6),
      );
      await ledger.ramp(
        TxKind.buy,
        AssetId.trxNile,
        tronAddress,
        toBaseUnits('250', 6),
      );
      await ledger.ramp(
        TxKind.buy,
        AssetId.ethSepolia,
        ethAddress,
        toBaseUnits('0.75', 18),
      );
      hash = ledger.history(AssetId.trxNile, tronAddress).first.hash;
    });
    await h.pump(tester);
    Future<void> shot(String name) async {
      final layer =
          tester.element(find.byType(MonvexApp)).renderObject!.debugLayer
              as OffsetLayer?;
      final root =
          layer ?? tester.binding.renderViews.first.debugLayer! as OffsetLayer;
      await tester.runAsync(() async {
        final img = await root.toImage(
          const Rect.fromLTWH(0, 0, 1170, 2532),
          pixelRatio: 0.45,
        );
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        final f = File('build/screens/$name.png');
        await f.create(recursive: true);
        await f.writeAsBytes(png!.buffer.asUint8List());
      });
    }

    await shot('unlock');
    await enterPin(tester, pin);
    await settle(tester, rounds: 14);
    for (final (name, route) in [
      ('home', '/wallet'),
      ('portfolio', '/portfolio'),
      ('history', '/history'),
      ('settings', '/settings'),
      ('asset', '/asset/trx-nile'),
      ('tx', '/tx/trx-nile/$hash'),
      ('receive', '/receive?asset=usdt-nile'),
      ('send', '/send?asset=usdt-nile&to=$otherTron&amount=12.5'),
      ('swap', '/swap'),
      ('buy', '/buy'),
      ('security', '/settings/security'),
    ]) {
      h.go(tester, route);
      await settle(tester, rounds: 8);
      await shot(name);
    }
    await h.dispose(tester);
  });
}
