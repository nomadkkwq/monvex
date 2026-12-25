import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/app_mode.dart';
import '../../config/assets.dart';
import '../../config/constants.dart';
import '../../core/api/api_client.dart';
import '../../core/crypto/amount.dart';
import '../../core/market/market.dart';
import '../../state/activity_state.dart';
import '../../state/core_providers.dart';
import '../../state/wallet_state.dart';
import '../../ui/common.dart';
import '../../ui/format.dart';
import '../../ui/motion.dart';
import '../../ui/price_chart.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../history/history_screens.dart';

Future<void> _refreshAll(WidgetRef ref) async {
  ref.invalidate(pricesProvider);
  ref.invalidate(chainHistoryProvider);
  ref.invalidate(balancesProvider);
  await ref.read(balancesProvider.future);
  await ref.read(outboxProvider.notifier).poll();
}

TextStyle _changeStyle(double v, {double size = 13}) => TextStyle(
  color: v.abs() < 0.005
      ? MvxColors.muted
      : v > 0
      ? MvxColors.success
      : MvxColors.danger,
  fontSize: size,
  fontWeight: FontWeight.w600,
  fontFeatures: tabularFigures,
);

/// Wallet tab: total, actions, assets and recent activity. Each part watches only what it shows, so a new
/// price or a poll of pending transfers does not rebuild the whole screen.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => _refreshAll(ref),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 28),
            children: [
              const _TopBar(),
              NetworkBanner(onRetry: () => _refreshAll(ref)),
              const Reveal(child: _BalanceCard()),
              const SizedBox(height: 20),
              const Reveal(order: 1, child: _Actions()),
              const Reveal(order: 2, child: _AssetsSection()),
              const Reveal(order: 3, child: _RecentSection()),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopBar extends ConsumerWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final unread = ref.watch(unreadCountProvider);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 8, 0),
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
    );
  }
}

class _BalanceCard extends ConsumerWidget {
  const _BalanceCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final (mode, fiat) = ref.watch(
      settingsProvider.select((s) => (s.mode, s.fiat)),
    );
    final balances = ref.watch(balancesProvider);
    final prices = ref.watch(pricesProvider).value;
    final hidden = ref.watch(balancesHiddenProvider);
    final demo = mode == AppMode.demo;
    final list = balances.value ?? const <AssetBalance>[];
    final total = totalValue(list, prices, fiat);
    final change = change24h(list, prices, fiat);
    final hasAssets = list.any((b) => (b.amount ?? BigInt.zero) > BigInt.zero);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: MvxDecor.hero(demo ? MvxColors.demo : MvxColors.accent),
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
                  tooltip: hidden ? l.homeShowBalance : l.homeHideBalance,
                  icon: Icon(
                    hidden
                        ? Icons.visibility_off_rounded
                        : Icons.visibility_rounded,
                    size: 20,
                  ),
                  onPressed: () =>
                      ref.read(balancesHiddenProvider.notifier).toggle(),
                ),
              ],
            ),
            const SizedBox(height: 4),
            if (balances.isLoading && !balances.hasValue)
              const SkeletonBox(width: 180, height: 44)
            else
              // A long amount shrinks to fit: cutting digits off would show a different number.
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: AmountText(
                  hidden
                      ? '••••••'
                      : total == null
                      ? '—'
                      : formatFiat(total, fiat, context.localeTag),
                  value: hidden ? null : total,
                  style: const TextStyle(
                    fontSize: 38,
                    height: 1.15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1,
                    fontFeatures: tabularFigures,
                  ),
                ),
              ),
            const SizedBox(height: 6),
            if (change != null && !hidden)
              Text(
                l.homeChange24h(
                  '${change.amount >= 0 ? '+' : '−'}${formatFiat(change.amount.abs(), fiat, context.localeTag)} (${formatPercent(change.percent, context.localeTag)})',
                ),
                style: _changeStyle(change.amount),
              ),
            const SizedBox(height: 4),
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
              style: const TextStyle(color: MvxColors.muted, fontSize: 12),
            ),
            if (hasAssets && ref.watch(apiClientProvider).configured) ...[
              const SizedBox(height: 18),
              const _PortfolioChart(height: 110),
            ],
          ],
        ),
      ),
    );
  }
}

/// Chart with its range switch and its loading, empty and error states.
class _ChartPanel extends StatelessWidget {
  const _ChartPanel({
    required this.data,
    required this.range,
    required this.fiat,
    required this.onRange,
    required this.onRetry,
    required this.height,
    this.masked = false,
    this.note,
  });
  final AsyncValue<PriceSeries> data;
  final ChartRange range;
  final Fiat fiat;
  final ValueChanged<ChartRange> onRange;
  final VoidCallback onRetry;
  final double height;
  final bool masked;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    // Matches PriceChart, so nothing moves when the data arrives.
    final full = height + 28;
    Widget message(String text, {VoidCallback? onTap}) => SizedBox(
      height: full,
      child: Center(
        child: onTap == null
            ? Text(
                text,
                textAlign: TextAlign.center,
                style: const TextStyle(color: MvxColors.muted),
              )
            : TextButton(
                onPressed: onTap,
                child: Text(text, textAlign: TextAlign.center),
              ),
      ),
    );
    final series = data.isLoading ? null : data.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (data.isLoading)
          Semantics(
            label: l.commonLoading,
            child: SkeletonBox(height: full, radius: MvxRadius.control),
          )
        else if (data.hasError)
          message(
            data.error is ApiException &&
                    (data.error! as ApiException).code == 'NOT_CONFIGURED'
                ? l.chartNoApi
                : l.homeChartError,
            onTap: onRetry,
          )
        else if (series == null || series.isEmpty)
          message(l.homeChartEmpty)
        else
          PriceChart(
            series: series,
            range: range,
            fiat: fiat,
            height: height,
            masked: masked,
          ),
        const SizedBox(height: MvxSpace.sm),
        RangePicker(value: range, onChanged: onRange),
        if (series?.synthetic == true) ...[
          const SizedBox(height: MvxSpace.sm),
          Text(
            l.homeChartDemo,
            style: const TextStyle(color: MvxColors.demo, fontSize: 12),
          ),
        ],
        if (note != null) ...[
          const SizedBox(height: MvxSpace.sm),
          Text(
            note!,
            style: const TextStyle(color: MvxColors.muted, fontSize: 12),
          ),
        ],
      ],
    );
  }
}

class _PortfolioChart extends ConsumerStatefulWidget {
  const _PortfolioChart({required this.height});
  final double height;

  @override
  ConsumerState<_PortfolioChart> createState() => _PortfolioChartState();
}

class _PortfolioChartState extends ConsumerState<_PortfolioChart> {
  ChartRange _range = ChartRange.week;

  @override
  Widget build(BuildContext context) => _ChartPanel(
    data: ref.watch(portfolioChartProvider(_range)),
    range: _range,
    fiat: ref.watch(settingsProvider.select((s) => s.fiat)),
    height: widget.height,
    masked: ref.watch(balancesHiddenProvider),
    onRange: (r) => setState(() => _range = r),
    onRetry: () => ref.invalidate(chartProvider),
    note: context.l10n.chartHoldingsNote,
  );
}

class _AssetChart extends ConsumerStatefulWidget {
  const _AssetChart(this.asset);
  final AssetInfo asset;

  @override
  ConsumerState<_AssetChart> createState() => _AssetChartState();
}

class _AssetChartState extends ConsumerState<_AssetChart> {
  ChartRange _range = ChartRange.week;

  @override
  Widget build(BuildContext context) {
    final fiat = ref.watch(settingsProvider.select((s) => s.fiat));
    final key = (id: widget.asset.coingeckoId, fiat: fiat, range: _range);
    return _ChartPanel(
      data: ref.watch(chartProvider(key)),
      range: _range,
      fiat: fiat,
      height: 170,
      onRange: (r) => setState(() => _range = r),
      onRetry: () => ref.invalidate(chartProvider(key)),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions();

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Action(
            icon: Icons.north_east_rounded,
            label: l.homeSend,
            primary: true,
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
    );
  }
}

class _AssetsSection extends ConsumerWidget {
  const _AssetsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final (mode, fiat) = ref.watch(
      settingsProvider.select((s) => (s.mode, s.fiat)),
    );
    final balances = ref.watch(balancesProvider);
    final prices = ref.watch(pricesProvider).value;
    final hidden = ref.watch(balancesHiddenProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(l.homeAssets),
        balances.when(
          loading: () => const SkeletonList(),
          error: (e, _) =>
              ErrorPanel(e, onRetry: () => ref.invalidate(balancesProvider)),
          data: (items) => Column(
            children: [
              // An amount that is not known is not an empty wallet.
              if (items.every((b) => b.amount == BigInt.zero))
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: mode == AppMode.demo
                      ? Notice(
                          l.demoEmptyText,
                          tone: NoticeTone.demo,
                          icon: Icons.add_card_rounded,
                        )
                      : const FaucetsCard(),
                ),
              MvxGroup(
                children: [
                  for (final b in items)
                    AssetTile(b, prices: prices, fiat: fiat, hidden: hidden),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RecentSection extends ConsumerWidget {
  const _RecentSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
              error: (e, _) => ErrorPanel(
                e,
                onRetry: () => ref.invalidate(chainHistoryProvider),
              ),
              data: (h) {
                final recent = h.items
                    .where((t) => !isLikelySpam(t))
                    .take(4)
                    .toList();
                if (recent.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Text(
                      l.homeNoActivity,
                      style: const TextStyle(color: MvxColors.muted),
                    ),
                  );
                }
                return MvxGroup(
                  children: [
                    for (final t in recent)
                      TxTile(t, key: ValueKey((t.assetId, t.hash))),
                  ],
                );
              },
            ),
      ],
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.label,
    required this.onTap,
    this.primary = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: Pressable(
          scale: 0.92,
          child: InkWell(
            onTap: () {
              Haptics.press();
              onTap();
            },
            borderRadius: BorderRadius.circular(MvxRadius.card),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
              child: Column(
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: primary
                            ? const [MvxColors.accentStrong, MvxColors.accent]
                            : const [MvxColors.surface3, MvxColors.surface2],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0x1AFFFFFF)),
                    ),
                    child: Icon(
                      icon,
                      color: primary ? MvxColors.accentInk : MvxColors.text,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12,
                      color: MvxColors.muted,
                    ),
                  ),
                ],
              ),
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
    final amount = balance.amount;
    final value = balance.fiatValue(prices, fiat);
    final change = prices?.change(a.id);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      onTap: () => context.push('/asset/${a.id.code}'),
      leading: Hero(tag: 'asset-${a.id.code}', child: AssetAvatar(a)),
      title: Row(
        children: [
          Text(a.symbol, style: const TextStyle(fontWeight: FontWeight.w700)),
          if (change != null) ...[
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                formatPercent(change, context.localeTag),
                maxLines: 1,
                style: _changeStyle(change, size: 12),
              ),
            ),
          ],
        ],
      ),
      subtitle: Text(
        a.network,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: MvxColors.muted, fontSize: 13),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (balance.stale)
            Tooltip(
              message: amount == null
                  ? context.l10n.homeOfflineShort
                  : context.l10n.homeLastKnown,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Icon(
                  Icons.cloud_off_rounded,
                  size: 18,
                  color: MvxColors.warning,
                ),
              ),
            ),
          if (amount != null)
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                AmountText(
                  hidden ? '••••' : formatAmount(amount, a.decimals),
                  value: hidden ? null : toDouble(amount, a.decimals),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    fontFeatures: tabularFigures,
                  ),
                ),
                if (value != null && !hidden)
                  Text(
                    formatFiat(value, fiat, context.localeTag),
                    style: const TextStyle(
                      color: MvxColors.muted,
                      fontSize: 13,
                      fontFeatures: tabularFigures,
                    ),
                  ),
              ],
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
    return MvxCard(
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

/// Portfolio tab: value, chart of today's holdings and allocation.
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
            final total = totalValue(held, prices, settings.fiat);
            final change = change24h(held, prices, settings.fiat);
            held.sort(
              (a, b) => (b.fiatValue(prices, settings.fiat) ?? 0).compareTo(
                a.fiatValue(prices, settings.fiat) ?? 0,
              ),
            );
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
              children: [
                Text(
                  l.homePortfolio,
                  style: const TextStyle(color: MvxColors.muted),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: AmountText(
                    hidden || total == null
                        ? (hidden ? '••••••' : '—')
                        : formatFiat(total, settings.fiat, context.localeTag),
                    value: hidden ? null : total,
                    style: const TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.8,
                      fontFeatures: tabularFigures,
                    ),
                  ),
                ),
                if (change != null && !hidden)
                  Text(
                    l.homeChange24h(
                      '${change.amount >= 0 ? '+' : '−'}${formatFiat(change.amount.abs(), settings.fiat, context.localeTag)} (${formatPercent(change.percent, context.localeTag)})',
                    ),
                    style: _changeStyle(change.amount),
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
                  const Reveal(
                    child: MvxCard(
                      padding: EdgeInsets.all(16),
                      child: _PortfolioChart(height: 160),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Semantics(
                    header: true,
                    child: Text(
                      l.analyticsAllocation,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Reveal(
                    order: 1,
                    child: MvxCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      child: Column(
                        children: [
                          for (final b in held)
                            _AllocationRow(
                              balance: b,
                              share: total == null || total == 0
                                  ? null
                                  : (b.fiatValue(prices, settings.fiat) ?? 0) /
                                        total,
                              change: prices?.change(b.asset.id),
                              hidden: hidden,
                            ),
                        ],
                      ),
                    ),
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
            Hero(tag: 'asset-${a.id.code}', child: AssetAvatar(a, size: 36)),
            const SizedBox(width: 14),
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
                          style: _changeStyle(change!, size: 12),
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
            Center(
              child: Hero(
                tag: 'asset-${asset.id.code}',
                child: AssetAvatar(asset, size: 64),
              ),
            ),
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
            Reveal(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                child: MvxCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l.homePriceOf(asset.symbol),
                        style: const TextStyle(color: MvxColors.muted),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Flexible(
                            child: AmountText(
                              price == null
                                  ? '—'
                                  : formatFiat(
                                      price,
                                      settings.fiat,
                                      context.localeTag,
                                    ),
                              value: price,
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                fontFeatures: tabularFigures,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          if (change != null)
                            Text(
                              '${formatPercent(change, context.localeTag)} · ${l.home24h}',
                              style: _changeStyle(change),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _AssetChart(asset),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: MvxCard(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  child: Column(
                    children: [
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
              MvxGroup(
                children: [
                  for (final t in history.take(20))
                    TxTile(t, key: ValueKey(t.hash)),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
