import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../config/assets.dart';
import '../../state/core_providers.dart';
import '../../state/wallet_state.dart';
import '../../ui/format.dart';
import '../../ui/motion.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';

/// Result of [pickAsset]; [asset] is null when "all assets" was chosen.
class AssetPick {
  const AssetPick(this.asset);
  final AssetId? asset;
}

/// Bottom sheet listing the assets of the current mode with their balances.
Future<AssetPick?> pickAsset(
  BuildContext context,
  WidgetRef ref, {
  required String title,
  bool sendableOnly = false,
  bool allowAll = false,
  AssetId? exclude,
}) {
  return showMvxSheet<AssetPick>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _AssetSheet(
      title: title,
      sendableOnly: sendableOnly,
      allowAll: allowAll,
      exclude: exclude,
    ),
  );
}

class _AssetSheet extends ConsumerWidget {
  const _AssetSheet({
    required this.title,
    required this.sendableOnly,
    required this.allowAll,
    this.exclude,
  });
  final String title;
  final bool sendableOnly;
  final bool allowAll;
  final AssetId? exclude;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final mode = ref.watch(settingsProvider.select((s) => s.mode));
    final balances =
        ref.watch(balancesProvider).value ?? const <AssetBalance>[];
    final hidden = ref.watch(balancesHiddenProvider);
    final assets = assetsForMode(mode).where((a) => a.id != exclude).toList();
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(title, style: Theme.of(context).textTheme.titleLarge),
          ),
          if (allowAll)
            ListTile(
              leading: const CircleAvatar(
                backgroundColor: MvxColors.surface3,
                child: Icon(Icons.apps_rounded),
              ),
              title: Text(l.historyAllAssets),
              onTap: () => Navigator.pop(context, const AssetPick(null)),
            ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final a in assets)
                  () {
                    final enabled = !sendableOnly || a.canSend;
                    BigInt? amount;
                    for (final b in balances) {
                      if (b.asset.id == a.id) amount = b.amount;
                    }
                    return ListTile(
                      enabled: enabled,
                      leading: AssetAvatar(a),
                      title: Text('${a.symbol} · ${a.name}'),
                      subtitle: Text(
                        enabled ? a.network : l.sendBtcReceiveOnly,
                        style: const TextStyle(color: MvxColors.muted),
                      ),
                      trailing: amount == null
                          ? null
                          : Text(
                              hidden
                                  ? '••••'
                                  : formatAmount(amount, a.decimals),
                            ),
                      onTap: () => Navigator.pop(context, AssetPick(a.id)),
                    );
                  }(),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}
