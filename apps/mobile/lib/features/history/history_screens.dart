import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/assets.dart';
import '../../core/chain/models.dart';
import '../../core/demo/demo_ledger.dart';
import '../../l10n/app_localizations.dart';
import '../../state/activity_state.dart';
import '../../state/wallet_state.dart';
import '../../ui/format.dart';
import '../../ui/motion.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../wallet/asset_picker.dart';

String txTitle(AppLocalizations l, ChainTx tx) => switch (tx.kind) {
  TxKind.buy => l.historyBuy,
  TxKind.sell => l.historySell,
  TxKind.swap => l.historySwap,
  TxKind.transfer => switch (tx.direction) {
    TxDirection.incoming => l.historyReceived,
    TxDirection.outgoing => l.historySent,
    TxDirection.self => l.historySelf,
  },
};

IconData _txIcon(ChainTx tx) => switch (tx.kind) {
  TxKind.buy => Icons.add_card_rounded,
  TxKind.sell => Icons.sell_outlined,
  TxKind.swap => Icons.swap_horiz_rounded,
  TxKind.transfer => switch (tx.direction) {
    TxDirection.incoming => Icons.south_west_rounded,
    TxDirection.outgoing => Icons.north_east_rounded,
    TxDirection.self => Icons.sync_alt_rounded,
  },
};

String _sign(ChainTx tx) => switch (tx.direction) {
  TxDirection.incoming => '+',
  TxDirection.outgoing => '−',
  TxDirection.self => '',
};

class TxTile extends ConsumerWidget {
  const TxTile(this.tx, {super.key});
  final ChainTx tx;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final asset = assetInfo(tx.assetId);
    final hidden = ref.watch(balancesHiddenProvider);
    // Sent from this phone and still waiting; `uncertain` when the network did not answer at the time.
    final (localPending, uncertain) = ref.watch(
      outboxProvider.select((o) {
        for (final e in o) {
          if (e.assetId == tx.assetId &&
              e.hash.toLowerCase() == tx.hash.toLowerCase()) {
            return (e.status == TxStatus.pending, e.uncertain);
          }
        }
        return (false, false);
      }),
    );
    final incoming = tx.direction == TxDirection.incoming;
    final amount = hidden
        ? '••••'
        : '${_sign(tx)}${formatCrypto(tx.amount, asset)}';
    return ListTile(
      onTap: () => context.push('/tx/${tx.assetId.code}/${tx.hash}'),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      leading: IconTile(
        _txIcon(tx),
        size: 42,
        color: incoming ? MvxColors.success : null,
      ),
      title: Text(
        txTitle(l, tx),
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        localPending && uncertain
            ? l.txUncertain
            : localPending
            ? l.historyLocalPending
            : isInternalCounterparty(tx.counterparty)
            ? '${asset.network} · ${tx.counterparty}'
            : '${asset.network} · ${shortAddress(tx.counterparty)}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: MvxColors.muted, fontSize: 13),
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            amount,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              fontFeatures: tabularFigures,
              color: tx.status == TxStatus.failed
                  ? MvxColors.subtle
                  : incoming
                  ? MvxColors.success
                  : MvxColors.text,
              decoration: tx.status == TxStatus.failed
                  ? TextDecoration.lineThrough
                  : null,
            ),
          ),
          const SizedBox(height: 4),
          if (tx.status != TxStatus.confirmed)
            StatusPill(tx.status)
          else
            Text(
              formatDateTime(tx.timestamp, context.localeTag),
              style: const TextStyle(color: MvxColors.subtle, fontSize: 12),
            ),
        ],
      ),
    );
  }
}

enum _Filter { all, incoming, outgoing, swap, ramp }

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  _Filter _filter = _Filter.all;
  AssetId? _asset;
  bool _showHidden = false;
  bool _shown = false;

  bool _matches(ChainTx tx) {
    if (_asset != null && tx.assetId != _asset) return false;
    return switch (_filter) {
      _Filter.all => true,
      _Filter.incoming =>
        tx.kind == TxKind.transfer && tx.direction == TxDirection.incoming,
      _Filter.outgoing =>
        tx.kind == TxKind.transfer && tx.direction != TxDirection.incoming,
      _Filter.swap => tx.kind == TxKind.swap,
      _Filter.ramp => tx.kind == TxKind.buy || tx.kind == TxKind.sell,
    };
  }

  String _dayLabel(AppLocalizations l, DateTime t) {
    final now = DateTime.now();
    final d = DateTime(t.toLocal().year, t.toLocal().month, t.toLocal().day);
    final today = DateTime(now.year, now.month, now.day);
    if (d == today) return l.historyToday;
    if (d == today.subtract(const Duration(days: 1))) return l.historyYesterday;
    return formatDay(t, context.localeTag);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final history = ref.watch(historyProvider);
    final filters = {
      _Filter.all: l.historyAll,
      _Filter.incoming: l.historyFilterIn,
      _Filter.outgoing: l.historyFilterOut,
      _Filter.swap: l.historyFilterSwap,
      _Filter.ramp: l.historyFilterRamp,
    };
    return Scaffold(
      appBar: AppBar(title: Text(l.historyTitle)),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(chainHistoryProvider.future),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: SizedBox(
                height: 52,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    ActionChip(
                      avatar: const Icon(Icons.tune_rounded, size: 18),
                      label: Text(
                        _asset == null
                            ? l.historyAllAssets
                            : assetInfo(_asset!).symbol,
                      ),
                      onPressed: () async {
                        final picked = await pickAsset(
                          context,
                          ref,
                          title: l.historyAllAssets,
                          allowAll: true,
                        );
                        if (picked != null) {
                          setState(() => _asset = picked.asset);
                        }
                      },
                    ),
                    const SizedBox(width: 8),
                    for (final f in _Filter.values) ...[
                      ChoiceChip(
                        label: Text(filters[f]!),
                        selected: _filter == f,
                        onSelected: (_) => setState(() => _filter = f),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
            ),
            ...history.when(
              loading: () => [
                const SliverToBoxAdapter(child: SkeletonList(rows: 6)),
              ],
              error: (e, _) => [
                SliverToBoxAdapter(
                  child: ErrorPanel(
                    e,
                    onRetry: () => ref.invalidate(chainHistoryProvider),
                  ),
                ),
              ],
              data: (result) {
                final all = result.items.where(_matches).toList();
                final spam = all.where(isLikelySpam).length;
                final items = _showHidden
                    ? all
                    : all.where((t) => !isLikelySpam(t)).toList();
                if (!_shown) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) setState(() => _shown = true);
                  });
                }
                final slivers = <Widget>[];
                if (result.failed.isNotEmpty) {
                  slivers.add(
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                      sliver: SliverToBoxAdapter(
                        child: Notice(
                          l.historyPartialError(
                            result.failed
                                .map((a) => assetInfo(a).symbol)
                                .join(', '),
                          ),
                          tone: NoticeTone.warning,
                        ),
                      ),
                    ),
                  );
                }
                if (items.isEmpty) {
                  slivers.add(
                    SliverToBoxAdapter(
                      child: EmptyPanel(
                        icon: Icons.receipt_long_rounded,
                        title: l.historyEmpty,
                      ),
                    ),
                  );
                } else {
                  // Days and transactions in one flat list; only the visible rows are built.
                  final rows = <Object>[];
                  String? day;
                  for (final tx in items) {
                    final label = _dayLabel(l, tx.timestamp);
                    if (label != day) rows.add(day = label);
                    rows.add(tx);
                  }
                  slivers.add(
                    SliverAnimatedOpacity(
                      opacity: _shown ? 1 : 0,
                      duration: MvxMotion.of(context, MvxMotion.base),
                      sliver: SliverList.builder(
                        itemCount: rows.length,
                        itemBuilder: (_, i) => switch (rows[i]) {
                          final ChainTx tx => TxTile(
                            tx,
                            key: ValueKey((tx.assetId, tx.hash)),
                          ),
                          final label => Padding(
                            padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
                            child: Semantics(
                              header: true,
                              child: Text(
                                '$label',
                                style: const TextStyle(
                                  color: MvxColors.muted,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        },
                      ),
                    ),
                  );
                }
                if (spam > 0) {
                  slivers.add(
                    SliverToBoxAdapter(
                      child: Center(
                        child: TextButton(
                          onPressed: () =>
                              setState(() => _showHidden = !_showHidden),
                          child: Text(
                            _showHidden
                                ? l.homeToggleHidden
                                : '${l.historyShowHidden} ($spam)',
                          ),
                        ),
                      ),
                    ),
                  );
                }
                slivers.add(
                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
                );
                return slivers;
              },
            ),
          ],
        ),
      ),
    );
  }
}

class TxDetailsScreen extends ConsumerWidget {
  const TxDetailsScreen({super.key, required this.assetId, required this.hash});
  final AssetId assetId;
  final String hash;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final asset = assetInfo(assetId);
    final entry = ref.watch(
      outboxProvider.select((o) {
        for (final e in o) {
          if (e.hash.toLowerCase() == hash.toLowerCase() &&
              e.assetId == assetId) {
            return e;
          }
        }
        return null;
      }),
    );
    final history = ref.watch(historyProvider);
    ChainTx? tx;
    for (final t in history.value?.items ?? const <ChainTx>[]) {
      if (t.hash.toLowerCase() == hash.toLowerCase() && t.assetId == assetId) {
        tx = t;
        break;
      }
    }
    tx ??= entry?.toChainTx();
    final addresses = ref.watch(sessionProvider.select((s) => s.addresses));
    return Scaffold(
      appBar: AppBar(title: Text(l.txTitle)),
      body: tx == null
          ? history.isLoading
                ? const SkeletonList()
                : EmptyPanel(
                    icon: Icons.search_off_rounded,
                    title: l.errorsGeneric,
                  )
          : () {
              final t = tx!;
              final own = addresses?.forChain(asset.chain) ?? '';
              final (from, to) = t.direction == TxDirection.incoming
                  ? (t.counterparty, own)
                  : (own, t.counterparty);
              final feeAsset = t.feeAssetId == null
                  ? null
                  : assetInfo(t.feeAssetId!);
              return ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Center(child: AssetAvatar(asset, size: 60)),
                  const SizedBox(height: 12),
                  Center(
                    child: Text(
                      '${_sign(t)}${formatCrypto(t.amount, asset, maxFraction: asset.decimals)}',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(child: StatusPill(t.status)),
                  if (t.simulated) ...[
                    const SizedBox(height: 16),
                    Notice(l.txDemoHash, tone: NoticeTone.demo),
                  ],
                  // A demo transaction has no network that could confirm it.
                  if (!t.simulated) ...[
                    const SizedBox(height: 20),
                    MvxCard(
                      padding: const EdgeInsets.all(16),
                      child: TxProgress(
                        status: t.status,
                        confirmations: entry?.confirmations,
                        required: entry?.requiredConfirmations,
                        uncertain: entry?.uncertain ?? false,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  MvxCard(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      child: Column(
                        children: [
                          InfoRow(l.txType, txTitle(l, t)),
                          InfoRow(l.txNetwork, asset.network),
                          InfoRow(
                            l.txDate,
                            formatDateTime(t.timestamp, context.localeTag),
                          ),
                          InfoRow(
                            l.txFrom,
                            from,
                            copy: !isInternalCounterparty(from),
                          ),
                          InfoRow(
                            l.txTo,
                            to,
                            copy: !isInternalCounterparty(to),
                          ),
                          if (t.fee != null && feeAsset != null)
                            InfoRow(
                              l.txFee,
                              formatCrypto(
                                t.fee!,
                                feeAsset,
                                maxFraction: feeAsset.decimals,
                              ),
                            ),
                          InfoRow(l.txHash, t.hash, copy: true),
                          if (entry?.apiStatus != null)
                            InfoRow(l.txTracked(entry!.apiStatus!), ''),
                        ],
                      ),
                    ),
                  ),
                  if (!t.simulated) ...[
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.open_in_new_rounded),
                      label: Text(l.txOpenExplorer),
                      onPressed: () => launchUrl(
                        Uri.parse(asset.chain.explorerTx(t.hash)),
                        mode: LaunchMode.externalApplication,
                      ),
                    ),
                  ],
                ],
              );
            }(),
    );
  }
}
