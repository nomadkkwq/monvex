import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../config/assets.dart';
import '../features/auth/auth_screens.dart';
import '../features/history/history_screens.dart';
import '../features/onboarding/onboarding_screens.dart';
import '../features/send/send_screens.dart';
import '../features/settings/settings_screens.dart';
import '../features/setup/setup_screens.dart';
import '../features/trade/trade_screens.dart';
import '../features/wallet/wallet_screens.dart';
import '../state/wallet_state.dart';
import '../ui/motion.dart';
import '../ui/widgets.dart';

const _setupPaths = {
  '/onboarding',
  '/create',
  '/create/phrase',
  '/create/verify',
  '/import',
  '/pin',
};

/// Where the session phase allows the user to be. Pure, so it is unit-tested.
String? redirectFor(SessionPhase phase, Uri uri) {
  final path = uri.path;
  switch (phase) {
    case SessionPhase.loading || SessionPhase.storageError:
      return path == '/splash' ? null : '/splash';
    case SessionPhase.noWallet:
      return _setupPaths.contains(path) ? null : '/onboarding';
    case SessionPhase.locked:
      if (path == '/unlock' || path == '/reset') return null;
      final keep = path != '/splash' && !_setupPaths.contains(path);
      return Uri(
        path: '/unlock',
        queryParameters: keep ? {'from': uri.toString()} : null,
      ).toString();
    case SessionPhase.unlocked:
      if (path == '/unlock') {
        final from = uri.queryParameters['from'];
        final safe =
            from != null &&
            from.startsWith('/') &&
            !from.startsWith('//') &&
            !from.startsWith('/unlock');
        return safe ? from : '/wallet';
      }
      if (path == '/splash' || path == '/reset' || _setupPaths.contains(path)) {
        return '/wallet';
      }
      // Web payment links (`/pay?id=pr_…`) once app links are configured for a real domain.
      if (path == '/pay') {
        final id = uri.queryParameters['id'];
        return id == null
            ? '/wallet'
            : Uri(path: '/send', queryParameters: {'pr': id}).toString();
      }
      return null;
  }
}

final _rootKey = GlobalKey<NavigatorState>();

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen(sessionProvider.select((s) => s.phase), (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  GoRoute page(
    String path,
    Widget Function(GoRouterState s) build, {
    bool root = false,
  }) => GoRoute(
    path: path,
    parentNavigatorKey: root ? _rootKey : null,
    builder: (_, s) => build(s),
  );

  final router = GoRouter(
    navigatorKey: _rootKey,
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (_, state) =>
        redirectFor(ref.read(sessionProvider).phase, state.uri),
    errorBuilder: (context, _) => Scaffold(
      appBar: AppBar(),
      body: EmptyPanel(
        icon: Icons.explore_off_rounded,
        title: context.l10n.errorsGeneric,
        action: FilledButton(
          onPressed: () => context.go('/wallet'),
          child: Text(context.l10n.commonBack),
        ),
      ),
    ),
    routes: [
      page('/splash', (_) => const SplashScreen()),
      page('/onboarding', (_) => const OnboardingScreen()),
      page('/create', (_) => const CreateWarningScreen()),
      page(
        '/create/phrase',
        (s) => SeedPhraseScreen(
          regenerated: s.uri.queryParameters['regenerated'] == '1',
        ),
      ),
      page('/create/verify', (_) => const SeedVerifyScreen()),
      page('/import', (_) => const ImportScreen()),
      page('/pin', (_) => const PinSetupScreen()),
      page('/unlock', (_) => const UnlockScreen()),
      page('/reset', (_) => const DeleteWalletScreen(requirePin: false)),
      page('/pay', (_) => const SplashScreen()),
      StatefulShellRoute(
        builder: (_, _, shell) => _TabShell(shell),
        navigatorContainerBuilder: (_, shell, children) =>
            TabFade(index: shell.currentIndex, children: children),
        branches: [
          StatefulShellBranch(
            routes: [page('/wallet', (_) => const DashboardScreen())],
          ),
          StatefulShellBranch(
            routes: [page('/portfolio', (_) => const PortfolioScreen())],
          ),
          StatefulShellBranch(
            routes: [page('/history', (_) => const HistoryScreen())],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                builder: (_, _) => const SettingsScreen(),
                routes: [
                  page('account', (_) => const AccountScreen(), root: true),
                  page('currency', (_) => const CurrencyScreen(), root: true),
                  page('language', (_) => const LanguageScreen(), root: true),
                  page('mode', (_) => const ModeScreen(), root: true),
                  page('phrase', (_) => const ShowPhraseScreen(), root: true),
                  page(
                    'delete',
                    (_) => const DeleteWalletScreen(requirePin: true),
                    root: true,
                  ),
                  GoRoute(
                    path: 'security',
                    parentNavigatorKey: _rootKey,
                    builder: (_, _) => const SecurityScreen(),
                    routes: [
                      page('pin', (_) => const ChangePinScreen(), root: true),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      page('/asset/:id', (s) {
        final id = AssetId.parse(s.pathParameters['id']);
        return id == null ? const _NotFound() : AssetDetailsScreen(assetId: id);
      }),
      page('/tx/:asset/:hash', (s) {
        final id = AssetId.parse(s.pathParameters['asset']);
        return id == null
            ? const _NotFound()
            : TxDetailsScreen(assetId: id, hash: s.pathParameters['hash']!);
      }),
      page('/send', (s) {
        final q = s.uri.queryParameters;
        return SendScreen(
          assetCode: q['asset'],
          to: q['to'],
          amount: q['amount'],
          requestId: q['pr'],
        );
      }),
      page(
        '/receive',
        (s) => ReceiveScreen(assetCode: s.uri.queryParameters['asset']),
      ),
      page(
        '/scan',
        (s) => ScanScreen(pick: s.uri.queryParameters['pick'] == '1'),
      ),
      page('/swap', (_) => const SwapScreen()),
      page('/buy', (_) => const BuyScreen()),
      page('/sell', (_) => const SellScreen()),
      page('/notifications', (_) => const NotificationsScreen()),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

class _TabShell extends StatelessWidget {
  const _TabShell(this.shell);
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      body: shell,
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Color(0x14FFFFFF))),
        ),
        child: NavigationBar(
          animationDuration: MvxMotion.of(context, MvxMotion.slow),
          selectedIndex: shell.currentIndex,
          onDestinationSelected: (i) {
            if (i != shell.currentIndex) Haptics.select();
            shell.goBranch(i, initialLocation: i == shell.currentIndex);
          },
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.account_balance_wallet_outlined),
              selectedIcon: const Icon(Icons.account_balance_wallet_rounded),
              label: l.tabsWallet,
            ),
            NavigationDestination(
              icon: const Icon(Icons.pie_chart_outline_rounded),
              selectedIcon: const Icon(Icons.pie_chart_rounded),
              label: l.tabsPortfolio,
            ),
            NavigationDestination(
              icon: const Icon(Icons.receipt_long_outlined),
              selectedIcon: const Icon(Icons.receipt_long_rounded),
              label: l.tabsHistory,
            ),
            NavigationDestination(
              icon: const Icon(Icons.settings_outlined),
              selectedIcon: const Icon(Icons.settings_rounded),
              label: l.tabsSettings,
            ),
          ],
        ),
      ),
    );
  }
}

class _NotFound extends StatelessWidget {
  const _NotFound();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: EmptyPanel(
      icon: Icons.search_off_rounded,
      title: context.l10n.errorsGeneric,
    ),
  );
}
