import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../config/app_mode.dart';
import '../config/assets.dart';
import '../core/api/api_client.dart';
import '../core/chain/models.dart';
import '../core/errors.dart';
import '../l10n/app_localizations.dart';
import '../state/core_providers.dart';
import 'theme.dart';

extension L10nContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
  String get localeTag => Localizations.localeOf(this).toLanguageTag();
}

/// Persistent label so demo and testnet balances can never be mistaken for real money.
class ModeBanner extends ConsumerWidget {
  const ModeBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(settingsProvider.select((s) => s.mode));
    final l = context.l10n;
    final (color, text) = switch (mode) {
      AppMode.demo => (MvxColors.demo, l.demoBanner),
      AppMode.testnet => (MvxColors.warning, l.commonTestnetBanner),
      AppMode.production => (MvxColors.danger, l.modeNamePRODUCTION),
    };
    return Semantics(
      container: true,
      label: text,
      child: Container(
        width: double.infinity,
        color: color.withValues(alpha: 0.14),
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
          ),
        ),
      ),
    );
  }
}

class AssetAvatar extends StatelessWidget {
  const AssetAvatar(this.asset, {super.key, this.size = 40});
  final AssetInfo asset;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: asset.color.withValues(alpha: 0.18),
          shape: BoxShape.circle,
          border: Border.all(color: asset.color.withValues(alpha: 0.5)),
        ),
        child: Text(
          asset.symbol.substring(0, 1),
          style: TextStyle(
            color: asset.color,
            fontWeight: FontWeight.w800,
            fontSize: size * 0.42,
          ),
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 12, 8),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                text,
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

enum NoticeTone { info, warning, danger, demo, success }

class Notice extends StatelessWidget {
  const Notice(this.text, {super.key, this.tone = NoticeTone.info, this.icon});
  final String text;
  final NoticeTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final color = switch (tone) {
      NoticeTone.info => MvxColors.muted,
      NoticeTone.warning => MvxColors.warning,
      NoticeTone.danger => MvxColors.danger,
      NoticeTone.demo => MvxColors.demo,
      NoticeTone.success => MvxColors.success,
    };
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(MvxRadius.control),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon ??
                (tone == NoticeTone.info
                    ? Icons.info_outline
                    : Icons.warning_amber_rounded),
            color: color,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(height: 1.35))),
        ],
      ),
    );
  }
}

class InfoRow extends StatelessWidget {
  const InfoRow(
    this.label,
    this.value, {
    super.key,
    this.copy = false,
    this.valueColor,
  });
  final String label;
  final String value;
  final bool copy;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(label, style: const TextStyle(color: MvxColors.muted)),
          ),
          Expanded(
            child: SelectableText(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(color: valueColor, fontWeight: FontWeight.w500),
            ),
          ),
          if (copy)
            IconButton(
              tooltip: context.l10n.commonCopy,
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.copy_rounded, size: 18),
              onPressed: () => copyToClipboard(context, value),
            ),
        ],
      ),
    );
  }
}

Future<void> copyToClipboard(
  BuildContext context,
  String value, {
  String? message,
}) async {
  await Clipboard.setData(ClipboardData(text: value));
  if (context.mounted) showSnack(context, message ?? context.l10n.copied);
}

void showSnack(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

/// Placeholder block. Static when the platform asks for reduced motion.
class SkeletonBox extends StatefulWidget {
  const SkeletonBox({super.key, this.width, this.height = 16, this.radius = 8});
  final double? width;
  final double height;
  final double radius;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: FadeTransition(
        opacity: Tween(begin: 0.45, end: 0.9).animate(_c),
        child: Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: MvxColors.surface3,
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        ),
      ),
    );
  }
}

class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key, this.rows = 4});
  final int rows;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: context.l10n.commonLoading,
      child: Column(
        children: [
          for (var i = 0; i < rows; i++)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Row(
                children: [
                  SkeletonBox(width: 40, height: 40, radius: 20),
                  SizedBox(width: 14),
                  Expanded(child: SkeletonBox(height: 14)),
                  SizedBox(width: 40),
                  SkeletonBox(width: 70, height: 14),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// User-facing text for an error. Never shows raw exception text that could contain internals.
String describeError(AppLocalizations l, Object error) {
  if (error is ApiException) {
    final base = switch (error.code) {
      'NOT_CONFIGURED' => l.accountNotConfigured,
      'NETWORK_ERROR' => l.errorsNetwork,
      'RATE_LIMITED' => l.errorsRateLimited,
      'INVALID_CREDENTIALS' => l.accountInvalidCredentials,
      'EMAIL_TAKEN' => l.accountEmailTaken,
      'WEAK_PASSWORD' => l.accountWeakPassword,
      _ => error.message,
    };
    return error.requestId == null
        ? base
        : '$base\n${l.errorsRequestId(error.requestId!)}';
  }
  if (error is ChainException) {
    return switch (error.code) {
      'INSUFFICIENT_FUNDS' => l.sendErrorsInsufficientWithFee,
      'KEY_MISMATCH' => l.resultErrorsKey,
      'UNSUPPORTED' || 'BAD_ADDRESS' => l.sendNotInMode,
      'BAD_AMOUNT' => l.sendErrorsAmountZero,
      'REJECTED' when error.detail != null => l.resultErrorsRejectedWith(
        error.detail!,
      ),
      'REJECTED' || 'BROADCAST_FAILED' => l.resultErrorsRejected,
      final c
          when c.startsWith('TX_') ||
              c == 'BROADCAST_MISMATCH' ||
              c == 'WRONG_CHAIN' =>
        l.resultErrorsTampered,
      _ =>
        error.detail == null
            ? l.resultErrorsRejected
            : l.resultErrorsRejectedWith(error.detail!),
    };
  }
  if (error is DioException) return l.resultErrorsNetwork;
  return l.errorsGeneric;
}

class ErrorPanel extends StatelessWidget {
  const ErrorPanel(this.error, {super.key, this.onRetry});
  final Object error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_rounded, color: MvxColors.muted, size: 32),
          const SizedBox(height: 12),
          Text(describeError(l, error), textAlign: TextAlign.center),
          if (onRetry != null) ...[
            const SizedBox(height: 12),
            TextButton(onPressed: onRetry, child: Text(l.commonRetry)),
          ],
        ],
      ),
    );
  }
}

class EmptyPanel extends StatelessWidget {
  const EmptyPanel({
    super.key,
    required this.icon,
    required this.title,
    this.text,
    this.action,
  });
  final IconData icon;
  final String title;
  final String? text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 40, color: MvxColors.subtle),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (text != null) ...[
            const SizedBox(height: 6),
            Text(
              text!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: MvxColors.muted, height: 1.4),
            ),
          ],
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    );
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill(this.status, {super.key});
  final TxStatus status;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final (color, text) = switch (status) {
      TxStatus.pending => (MvxColors.warning, l.historyStatusPending),
      TxStatus.confirmed => (MvxColors.success, l.historyStatusConfirmed),
      TxStatus.failed => (MvxColors.danger, l.historyStatusFailed),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// A full-width primary action with a busy state.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    this.onPressed,
    this.busy = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: busy ? null : onPressed,
      child: busy
          ? SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.4,
                semanticsLabel: context.l10n.commonLoading,
              ),
            )
          : Text(label),
    );
  }
}

/// Picker row that opens a bottom sheet, used instead of dropdowns.
class PickerTile extends StatelessWidget {
  const PickerTile({
    super.key,
    required this.label,
    required this.value,
    this.leading,
    this.onTap,
  });
  final String label;
  final String value;
  final Widget? leading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: MvxColors.surface2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(MvxRadius.control),
        side: const BorderSide(color: MvxColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onTap,
        leading: leading,
        title: Text(
          label,
          style: const TextStyle(color: MvxColors.muted, fontSize: 13),
        ),
        subtitle: Text(
          value,
          style: const TextStyle(
            color: MvxColors.text,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        trailing: onTap == null ? null : const Icon(Icons.expand_more_rounded),
      ),
    );
  }
}
