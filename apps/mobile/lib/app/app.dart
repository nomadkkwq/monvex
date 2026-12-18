import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../config/constants.dart';
import '../l10n/app_localizations.dart';
import '../state/core_providers.dart';
import '../state/wallet_state.dart';
import '../ui/common.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'router.dart';

class MonvexApp extends ConsumerStatefulWidget {
  const MonvexApp({super.key});

  @override
  ConsumerState<MonvexApp> createState() => _MonvexAppState();
}

class _MonvexAppState extends ConsumerState<MonvexApp>
    with WidgetsBindingObserver {
  DateTime? _leftAt;
  bool _covered = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Covers the screen whenever the app is not in front (so the app switcher snapshot shows no
  /// balances or phrase) and locks the wallet after the auto-lock delay in the background.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        final left = _leftAt;
        _leftAt = null;
        setState(() => _covered = false);
        if (left != null) {
          final limit = Duration(
            seconds: ref.read(settingsProvider).autoLockSeconds,
          );
          if (DateTime.now().difference(left) >= limit) {
            ref.read(sessionProvider.notifier).lock();
          }
        }
      case AppLifecycleState.inactive:
        setState(() => _covered = true);
      case AppLifecycleState.hidden || AppLifecycleState.paused:
        _leftAt ??= DateTime.now();
        setState(() => _covered = true);
      case AppLifecycleState.detached:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    final locale = ref.watch(settingsProvider.select((s) => s.locale));
    return MaterialApp.router(
      onGenerateTitle: (_) => appName,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      themeMode: ThemeMode.dark,
      locale: locale == null ? null : Locale(locale),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      routerConfig: router,
      builder: (context, child) => Stack(
        children: [
          Column(
            children: [
              ColoredBox(
                color: MvxColors.bg,
                child: SafeArea(bottom: false, child: const ModeBanner()),
              ),
              Expanded(
                child: MediaQuery.removePadding(
                  context: context,
                  removeTop: true,
                  child: child ?? const SizedBox(),
                ),
              ),
            ],
          ),
          if (_covered) const Positioned.fill(child: _PrivacyCover()),
        ],
      ),
    );
  }
}

class _PrivacyCover extends StatelessWidget {
  const _PrivacyCover();

  @override
  Widget build(BuildContext context) => const ColoredBox(
    color: MvxColors.bg,
    child: Center(child: MonvexLogo(size: 64)),
  );
}
