import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'core/storage/kv_store.dart';
import 'state/core_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final kv = await PrefsKvStore.open();
  runApp(
    ProviderScope(
      overrides: [kvStoreProvider.overrideWithValue(kv)],
      child: const MonvexApp(),
    ),
  );
}
