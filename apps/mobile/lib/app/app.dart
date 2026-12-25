import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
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
  Timer? _idle;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void didChangeAccessibilityFeatures() => setState(() {});

  bool _onKey(KeyEvent _) {
    _touched();
    return false;
  }

  /// Restarts the countdown to the lock for a phone left lying open.
  void _touched() {
    _idle?.cancel();
    if (ref.read(sessionProvider).phase != SessionPhase.unlocked) return;
    final seconds = max(
      ref.read(settingsProvider).autoLockSeconds,
      SecurityConfig.minIdleLockSeconds,
    );
    _idle = Timer(
      Duration(seconds: seconds),
      () => ref.read(sessionProvider.notifier).lock(),
    );
  }

  @override
  void dispose() {
    _idle?.cancel();
    HardwareKeyboard.instance.removeHandler(_onKey);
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
    ref.listen(sessionProvider.select((s) => s.phase), (_, _) => _touched());
    ref.listen(
      settingsProvider.select((s) => s.autoLockSeconds),
      (_, _) => _touched(),
    );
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
      builder: (context, child) => _reduceMotion(
        context,
        Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (_) => _touched(),
          onPointerMove: (_) => _touched(),
          child: Stack(
            children: [
              Column(
                children: [
                  ColoredBox(
                    color: MvxColors.bg,
                    child: const SafeArea(
                      bottom: false,
                      // Outside of every Scaffold, so it needs its own text style.
                      child: Material(
                        type: MaterialType.transparency,
                        child: ModeBanner(),
                      ),
                    ),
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
        ),
      ),
    );
  }

  /// iOS reports "Reduce Motion" separately from Android's "Remove animations"; the app treats both alike.
  Widget _reduceMotion(BuildContext context, Widget child) {
    final media = MediaQuery.of(context);
    final ios = View.of(context)
        .platformDispatcher
        .accessibilityFeatures
        .reduceMotion;
    return MediaQuery(
      data: media.copyWith(disableAnimations: media.disableAnimations || ios),
      child: child,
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
