import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/app_mode.dart';
import '../../config/assets.dart';
import '../../config/constants.dart';
import '../../core/market/market.dart';
import '../../state/activity_state.dart';
import '../../state/core_providers.dart';
import '../../state/wallet_state.dart';
import '../../ui/common.dart';
import '../../ui/format.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../history/history_screens.dart';

Future<void> _refreshAll(WidgetRef ref) async {
  ref.invalidate(pricesProvider);
  ref.invalidate(historyProvider);
  ref.invalidate(balancesProvider);
  await ref.read(balancesProvider.future);
  await ref.read(outboxProvider.notifier).poll();
}

double? _total(List<AssetBalance> balances, PriceBook? prices, Fiat fiat) {
  if (prices == null) return null;
  var sum = 0.0;
  var any = false;
  for (final b in balances) {
    final v = b.fiatValue(prices, fiat);
    if (v != null) {
      sum += v;
      any = true;
    }
  }
  return any ? sum : null;
}

/// Wallet tab: total, actions, assets and recent activity.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final settings = ref.watch(settingsProvider);
    final balances = ref.watch(balancesProvider);
    final prices = ref.watch(pricesProvider).value;
    final hidden = ref.watch(balancesHiddenProvider);
    final unread = ref.watch(unreadCountProvider);
    final demo = settings.mode == AppMode.demo;
    final list = balances.value ?? const <AssetBalance>[];
    final empty =
        balances.hasValue &&
        list.every((b) => (b.amount ?? BigInt.zero) == BigInt.zero);
    final total = _total(list, prices, settings.fiat);
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => _refreshAll(ref),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
                child: Row(
                  children: [
                    const MonvexLogo(size: 30),
                    const Spacer(),
                    IconButton(
                      tooltip: l.scanTitle,
                      icon: const Icon(Icons.qr_code_scanner_rounded),
                      onPressed: () => context.push('/scan'),
                    ),
                    IconButton(
                      tooltip: l.notificationsTitle,
                      icon: Badge(
                        isLabelVisible: unread > 0,
                        label: Text('$unread'),
                        child: const Icon(Icons.notifications_none_rounded),
                      ),
                      onPressed: () => context.push('/notifications'),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(MvxRadius.card),
                    gradient: LinearGradient(
                      colors: [
                        (demo ? MvxColors.demo : MvxColors.accent).withValues(
                          alpha: 0.22,
                        ),
                        MvxColors.surface,
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    border: Border.all(color: MvxColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${l.homeTotalBalance} · ${demo ? l.homeDemoWallet : l.homeTestnetWallet}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: MvxColors.muted),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            tooltip: hidden
                                ? l.homeShowBalance
                                : l.homeHideBalance,
                            icon: Icon(
                              hidden
                                  ? Icons.visibility_off_rounded
                                  : Icons.visibility_rounded,
                              size: 20,
                            ),
                            onPressed: () => ref
                                .read(balancesHiddenProvider.notifier)
                                .toggle(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      if (balances.isLoading && !balances.hasValue)
                        const SkeletonBox(width: 180, height: 38)
                      else
                        Text(
                          hidden
                              ? '••••••'
                              : total == null
                              ? '—'
                              : formatFiat(
                                  total,
                                  settings.fiat,
                                  context.localeTag,
                                ),
                          style: Theme.of(context).textTheme.displaySmall
                              ?.copyWith(
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.5,
                              ),
                        ),
                      const SizedBox(height: 6),
                      Text(
                        prices == null
                            ? l.homeNoPrices
                            : prices.synthetic
                            ? l.pricesDemoNote
                            : demo
                            ? l.homePriceAt(
                                formatDateTime(prices.asOf, context.localeTag),
                              )
                            : l.homeEstimate,
                        style: const TextStyle(
                          color: MvxColors.subtle,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    _Action(
                      icon: Icons.north_east_rounded,
                      label: l.homeSend,
                      onTap: () => context.push('/send'),
                    ),
                    _Action(
                      icon: Icons.south_west_rounded,
                      label: l.homeReceive,
                      onTap: () => context.push('/receive'),
                    ),
                    _Action(
                      icon: Icons.swap_horiz_rounded,
                      label: l.homeSwap,
                      onTap: () => context.push('/swap'),
                    ),
                    _Action(
                      icon: Icons.add_rounded,
                      label: l.homeBuy,
                      onTap: () => context.push('/buy'),
                    ),
                    _Action(
                      icon: Icons.sell_outlined,
                      label: l.homeSell,
                      onTap: () => context.push('/sell'),
                    ),
                  ],
                ),
              ),
              SectionTitle(l.homeAssets),
              ...balances.when(
                loading: () => [const SkeletonList()],
                error: (e, _) => [
                  ErrorPanel(
                    e,
                    onRetry: () => ref.invalidate(balancesProvider),
                  ),
                ],
                data: (items) => [
                  if (empty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                      child: demo
                          ? Notice(
                              l.demoEmptyText,
                              tone: NoticeTone.demo,
                              icon: Icons.add_card_rounded,
                            )
                          : const FaucetsCard(),
                    ),
                  for (final b in items)
                    AssetTile(
                      b,
                      prices: prices,
                      fiat: settings.fiat,
                      hidden: hidden,
                    ),
                ],
              ),
              SectionTitle(
                l.homeRecent,
                trailing: TextButton(
                  onPressed: () => context.go('/history'),
                  child: Text(l.homeSeeAll),
                ),
              ),
              ref
                  .watch(historyProvider)
                  .when(
                    loading: () => const SkeletonList(rows: 3),
                    error: (e, _) => ErrorPanel(e),
                    data: (h) {
                      final recent = h.items
                          .where((t) => !isLikelySpam(t))
                          .take(4)
                          .toList();
                      if (recent.isEmpty) {
                        return Padding(
                          padding: const EdgeInsets.all(20),
                          child: Text(
                            l.homeNoActivity,
                            style: const TextStyle(color: MvxColors.muted),
                          ),
                        );
                      }
                      return Column(
                        children: [for (final t in recent) TxTile(t)],
                      );
                    },
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Column(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: MvxColors.surface2,
                    shape: BoxShape.circle,
                    border: Border.all(color: MvxColors.border),
                  ),
                  child: Icon(icon, color: MvxColors.accentStrong),
                ),
                const SizedBox(height: 6),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, color: MvxColors.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AssetTile extends StatelessWidget {
  const AssetTile(
    this.balance, {
    super.key,
    required this.prices,
    required this.fiat,
    required this.hidden,
  });
  final AssetBalance balance;
  final PriceBook? prices;
  final Fiat fiat;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final a = balance.asset;
    final value = balance.fiatValue(prices, fiat);
    final change = prices?.change(a.id);
    return ListTile(
      onTap: () => context.push('/asset/${a.id.code}'),
      leading: AssetAvatar(a),
      title: Text(
        a.symbol,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        change == null
            ? a.network
            : '${a.network} · ${formatPercent(change, context.localeTag)}',
        style: TextStyle(
          color: change == null
              ? MvxColors.muted
              : change >= 0
              ? MvxColors.success
              : MvxColors.danger,
          fontSize: 13,
        ),
      ),
      trailing: balance.error != null
          ? Tooltip(
              message: context.l10n.homeOfflineShort,
              child: const Icon(
                Icons.cloud_off_rounded,
                color: MvxColors.subtle,
              ),
            )
          : Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  hidden ? '••••' : formatAmount(balance.amount!, a.decimals),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                if (value != null && !hidden)
                  Text(
                    formatFiat(value, fiat, context.localeTag),
                    style: const TextStyle(
                      color: MvxColors.muted,
                      fontSize: 13,
                    ),
                  ),
              ],
            ),
    );
  }
}

class FaucetsCard extends StatelessWidget {
  const FaucetsCard({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l.homeEmptyTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              l.homeEmptyText,
              style: const TextStyle(color: MvxColors.muted, height: 1.4),
            ),
            const SizedBox(height: 8),
            for (final f in faucets)
              TextButton.icon(
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: Text(f.label),
                onPressed: () => launchUrl(
                  Uri.parse(f.url),
                  mode: LaunchMode.externalApplication,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Portfolio tab: allocation and 24h change from market prices. No price history is drawn,
/// because the API provides current prices only.
class PortfolioScreen extends ConsumerWidget {
  const PortfolioScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final settings = ref.watch(settingsProvider);
    final balances = ref.watch(balancesProvider);
    final pricesAsync = ref.watch(pricesProvider);
    final prices = pricesAsync.value;
    final hidden = ref.watch(balancesHiddenProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l.tabsPortfolio)),
      body: RefreshIndicator(
        onRefresh: () => _refreshAll(ref),
        child: balances.when(
          loading: () => const SkeletonList(rows: 5),
          error: (e, _) =>
              ErrorPanel(e, onRetry: () => ref.invalidate(balancesProvider)),
          data: (items) {
            final held = items
                .where((b) => (b.amount ?? BigInt.zero) > BigInt.zero)
                .toList();
            final total = _total(held, prices, settings.fiat);
            held.sort(
              (a, b) => (b.fiatValue(prices, settings.fiat) ?? 0).compareTo(
                a.fiatValue(prices, settings.fiat) ?? 0,
              ),
            );
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  l.homePortfolio,
                  style: const TextStyle(color: MvxColors.muted),
                ),
                const SizedBox(height: 4),
                Text(
                  hidden || total == null
                      ? (hidden ? '••••••' : '—')
                      : formatFiat(total, settings.fiat, context.localeTag),
                  style: Theme.of(context).textTheme.headlineMedium
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                if (prices == null && !pricesAsync.isLoading)
                  Notice(l.homeNoPrices, tone: NoticeTone.warning)
                else if (prices != null)
                  Text(
                    prices.synthetic ? l.pricesDemoNote : l.assetEstimateNote,
                    style: const TextStyle(
                      color: MvxColors.subtle,
                      fontSize: 12,
                    ),
                  ),
                const SizedBox(height: 20),
                if (held.isEmpty)
                  EmptyPanel(
                    icon: Icons.pie_chart_outline_rounded,
                    title: l.portfolioEmpty,
                  )
                else ...[
                  Text(
                    l.analyticsAllocation,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  for (final b in held)
                    _AllocationRow(
                      balance: b,
                      share: total == null || total == 0
                          ? null
                          : (b.fiatValue(prices, settings.fiat) ?? 0) / total,
                      change: prices?.change(b.asset.id),
                      hidden: hidden,
                    ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _AllocationRow extends StatelessWidget {
  const _AllocationRow({
    required this.balance,
    required this.share,
    required this.change,
    required this.hidden,
  });
  final AssetBalance balance;
  final double? share;
  final double? change;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final a = balance.asset;
    return InkWell(
      onTap: () => context.push('/asset/${a.id.code}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            AssetAvatar(a, size: 36),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        a.symbol,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          a.network,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: MvxColors.subtle,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      Text(
                        share == null
                            ? ''
                            : '${(share! * 100).toStringAsFixed(1)}%',
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: share ?? 0,
                      minHeight: 6,
                      color: a.color,
                      backgroundColor: MvxColors.surface3,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          hidden ? '••••' : formatCrypto(balance.amount!, a),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: MvxColors.muted,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      if (change != null)
                        Text(
                          formatPercent(change!, context.localeTag),
                          semanticsLabel:
                              '${context.l10n.portfolioChange} ${formatPercent(change!, context.localeTag)}',
                          style: TextStyle(
                            fontSize: 12,
                            color: change! >= 0
                                ? MvxColors.success
                                : MvxColors.danger,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AssetDetailsScreen extends ConsumerWidget {
  const AssetDetailsScreen({super.key, required this.assetId});
  final AssetId assetId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final asset = assetInfo(assetId);
    final settings = ref.watch(settingsProvider);
    final prices = ref.watch(pricesProvider).value;
    final hidden = ref.watch(balancesHiddenProvider);
    final address =
        ref
            .watch(sessionProvider.select((s) => s.addresses))
            ?.forChain(asset.chain) ??
        '';
    AssetBalance? balance;
    for (final b
        in ref.watch(balancesProvider).value ?? const <AssetBalance>[]) {
      if (b.asset.id == assetId) balance = b;
    }
    final price = prices?.price(assetId, settings.fiat);
    final change = prices?.change(assetId);
    final value = balance?.fiatValue(prices, settings.fiat);
    final history = ref
        .watch(historyProvider)
        .value
        ?.items
        .where((t) => t.assetId == assetId && !isLikelySpam(t));
    final available = assetsForMode(settings.mode).any((a) => a.id == assetId);
    return Scaffold(
      appBar: AppBar(title: Text('${asset.symbol} · ${asset.network}')),
      body: RefreshIndicator(
        onRefresh: () => _refreshAll(ref),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(vertical: 16),
          children: [
            Center(child: AssetAvatar(asset, size: 60)),
            const SizedBox(height: 12),
            Center(
              child: Text(
                hidden || balance?.amount == null
                    ? '••••'
                    : formatCrypto(balance!.amount!, asset),
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            if (value != null && !hidden)
              Center(
                child: Text(
                  formatFiat(value, settings.fiat, context.localeTag),
                  style: const TextStyle(color: MvxColors.muted),
                ),
              ),
            const SizedBox(height: 20),
            if (available)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: asset.canSend
                            ? () => context.push('/send?asset=${asset.id.code}')
                            : null,
                        icon: const Icon(Icons.north_east_rounded),
                        label: Text(l.homeSend),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            context.push('/receive?asset=${asset.id.code}'),
                        icon: const Icon(Icons.south_west_rounded),
                        label: Text(l.homeReceive),
                      ),
                    ),
                  ],
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Notice(l.sendNotInMode),
              ),
            if (!asset.canSend)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: Notice(l.sendBtcReceiveOnly),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  child: Column(
                    children: [
                      if (price != null)
                        InfoRow(
                          l.assetPrice,
                          change == null
                              ? formatFiat(
                                  price,
                                  settings.fiat,
                                  context.localeTag,
                                )
                              : '${formatFiat(price, settings.fiat, context.localeTag)}  ${formatPercent(change, context.localeTag)}',
                        ),
                      InfoRow(l.txNetwork, asset.network),
                      if (asset.standard != null)
                        InfoRow(l.txType, asset.standard!),
                      if (asset.contract != null)
                        InfoRow(l.assetContract, asset.contract!, copy: true),
                      InfoRow(l.receiveYourAddress, address, copy: true),
                    ],
                  ),
                ),
              ),
            ),
            if (settings.mode != AppMode.demo)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: TextButton.icon(
                  icon: const Icon(Icons.open_in_new_rounded, size: 18),
                  label: Text(l.assetExplorer),
                  onPressed: () => launchUrl(
                    Uri.parse(asset.chain.explorerAddress(address)),
                    mode: LaunchMode.externalApplication,
                  ),
                ),
              ),
            if (price != null && settings.mode == AppMode.testnet)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                child: Text(
                  l.assetEstimateNote,
                  style: const TextStyle(color: MvxColors.subtle, fontSize: 12),
                ),
              ),
            SectionTitle(l.historyTitle),
            if (history == null)
              const SkeletonList(rows: 3)
            else if (history.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  l.historyEmpty,
                  style: const TextStyle(color: MvxColors.muted),
                ),
              )
            else
              for (final t in history.take(20)) TxTile(t),
          ],
        ),
      ),
    );
  }
}
