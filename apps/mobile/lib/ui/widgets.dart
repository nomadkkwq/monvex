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
import '../state/wallet_state.dart';
import 'motion.dart';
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
        color: color.withValues(alpha: 0.12),
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                text,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Coin mark. Tokens carry the mark of their network in the corner: USDT exists on several networks, and
/// sending to the wrong one loses it.
class AssetAvatar extends StatelessWidget {
  const AssetAvatar(this.asset, {super.key, this.size = 42});
  final AssetInfo asset;
  final double size;

  static Color _chainColor(Chain c) => switch (c) {
    Chain.eth => const Color(0xFF627EEA),
    Chain.tron => const Color(0xFFFF4B4B),
    Chain.btc => const Color(0xFFF7931A),
  };

  @override
  Widget build(BuildContext context) {
    final color = asset.color;
    final badge = size * 0.42;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [
                    Color.alphaBlend(
                      color.withValues(alpha: 0.38),
                      MvxColors.surface2,
                    ),
                    Color.alphaBlend(
                      color.withValues(alpha: 0.16),
                      MvxColors.surface2,
                    ),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(color: color.withValues(alpha: 0.45)),
              ),
              child: CustomPaint(
                size: Size.square(size * 0.5),
                painter: _CoinGlyph(asset.native ? asset.chain : null),
              ),
            ),
            if (!asset.native)
              Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  width: badge,
                  height: badge,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _chainColor(asset.chain),
                    shape: BoxShape.circle,
                    border: Border.all(color: MvxColors.surface, width: 2),
                  ),
                  child: CustomPaint(
                    size: Size.square(badge * 0.5),
                    painter: _CoinGlyph(asset.chain),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Simple geometric marks, drawn instead of shipping other companies' logos. Null draws the dollar token.
class _CoinGlyph extends CustomPainter {
  const _CoinGlyph(this.chain);
  final Chain? chain;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final stroke = Paint()
      ..color = MvxColors.text
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.1
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    Offset p(double x, double y) => Offset(x * s, y * s);
    Path poly(List<Offset> pts) => Path()..addPolygon(pts, true);
    switch (chain) {
      case Chain.eth:
        canvas
          ..drawPath(
            poly([p(.5, 0), p(.82, .5), p(.5, .7), p(.18, .5)]),
            stroke,
          )
          ..drawPath(
            Path()..addPolygon([p(.18, .68), p(.5, 1), p(.82, .68)], false),
            stroke,
          );
      case Chain.tron:
        canvas
          ..drawPath(
            poly([p(.05, .1), p(.72, .22), p(.95, .42), p(.45, .97)]),
            stroke,
          )
          ..drawLine(p(.72, .22), p(.45, .97), stroke)
          ..drawLine(p(.05, .1), p(.6, .5), stroke);
      case Chain.btc:
        canvas
          ..drawPath(
            Path()
              ..moveTo(.28 * s, .14 * s)
              ..lineTo(.58 * s, .14 * s)
              ..cubicTo(.86 * s, .14 * s, .86 * s, .48 * s, .58 * s, .48 * s)
              ..lineTo(.28 * s, .48 * s)
              ..moveTo(.58 * s, .48 * s)
              ..cubicTo(.94 * s, .48 * s, .94 * s, .86 * s, .6 * s, .86 * s)
              ..lineTo(.28 * s, .86 * s)
              ..close(),
            stroke,
          )
          ..drawLine(p(.28, .14), p(.28, .86), stroke)
          ..drawLine(p(.46, 0), p(.46, .14), stroke)
          ..drawLine(p(.46, .86), p(.46, 1), stroke);
      case null:
        canvas
          ..drawLine(p(.14, .12), p(.86, .12), stroke)
          ..drawLine(p(.5, .12), p(.5, .98), stroke)
          ..drawOval(Rect.fromLTRB(0, .34 * s, s, .62 * s), stroke);
    }
  }

  @override
  bool shouldRepaint(_CoinGlyph old) => old.chain != chain;
}

/// Raised container used for grouped content.
class MvxCard extends StatelessWidget {
  const MvxCard({super.key, required this.child, this.padding});
  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: MvxDecor.card,
    child: Material(
      type: MaterialType.transparency,
      borderRadius: BorderRadius.circular(MvxRadius.card),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: padding ?? EdgeInsets.zero, child: child),
    ),
  );
}

/// Rows in one card, separated by hairlines.
class MvxGroup extends StatelessWidget {
  const MvxGroup({super.key, required this.children, this.indent = 70});
  final List<Widget> children;

  /// Where the hairlines start, so that they line up with the row titles.
  final double indent;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: MvxSpace.lg),
    child: MvxCard(
      child: Column(
        children: [
          for (final (i, child) in children.indexed) ...[
            if (i > 0)
              Padding(
                padding: EdgeInsetsDirectional.only(start: indent),
                child: const Divider(height: 1),
              ),
            child,
          ],
        ],
      ),
    ),
  );
}

/// Icon on a rounded tile, used at the start of rows.
class IconTile extends StatelessWidget {
  const IconTile(this.icon, {super.key, this.color, this.size = 38});
  final IconData icon;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: (color ?? MvxColors.text).withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(MvxRadius.small),
    ),
    child: Icon(icon, size: size * 0.52, color: color ?? MvxColors.text),
  );
}

/// Tells that amounts on the screen are old, and offers to try again.
class NetworkBanner extends ConsumerWidget {
  const NetworkBanner({super.key, required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final status = ref.watch(networkStatusProvider);
    final known = ref.watch(
      balancesProvider.select(
        (b) => (b.value ?? const []).any((x) => x.amount != null),
      ),
    );
    final connecting = status == NetworkStatus.connecting;
    return AnimatedSize(
      duration: MvxMotion.of(context, MvxMotion.base),
      curve: MvxMotion.enter,
      alignment: Alignment.topCenter,
      child: status == NetworkStatus.online
          ? const SizedBox(width: double.infinity)
          : Semantics(
              liveRegion: true,
              container: true,
              child: Container(
                margin: const EdgeInsets.fromLTRB(
                  MvxSpace.lg,
                  MvxSpace.sm,
                  MvxSpace.lg,
                  0,
                ),
                padding: const EdgeInsetsDirectional.fromSTEB(14, 6, 6, 6),
                decoration: BoxDecoration(
                  color: MvxColors.warning.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(MvxRadius.control),
                  border: Border.all(
                    color: MvxColors.warning.withValues(alpha: 0.30),
                  ),
                ),
                child: Row(
                  children: [
                    SizedBox.square(
                      dimension: 20,
                      child: connecting
                          ? const Padding(
                              padding: EdgeInsets.all(2),
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: MvxColors.warning,
                              ),
                            )
                          : const Icon(
                              Icons.cloud_off_rounded,
                              size: 20,
                              color: MvxColors.warning,
                            ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        connecting
                            ? l.commonConnecting
                            : known
                            ? l.homeOffline
                            : l.homeOfflineNoData,
                        style: const TextStyle(fontSize: 13, height: 1.35),
                      ),
                    ),
                    TextButton(
                      onPressed: connecting ? null : onRetry,
                      child: Text(l.commonRetry),
                    ),
                  ],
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
              style: TextStyle(
                color: valueColor,
                fontWeight: FontWeight.w500,
                fontFeatures: tabularFigures,
              ),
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
          const IconTile(
            Icons.cloud_off_rounded,
            size: 56,
            color: MvxColors.muted,
          ),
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
          IconTile(icon, size: 64, color: MvxColors.muted),
          const SizedBox(height: 16),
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
    return AnimatedContainer(
      duration: MvxMotion.of(context, MvxMotion.base),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            switch (status) {
              TxStatus.pending => Icons.schedule_rounded,
              TxStatus.confirmed => Icons.check_rounded,
              TxStatus.failed => Icons.close_rounded,
            },
            size: 13,
            color: color,
          ),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// How far a transfer has got: sent, in a block, confirmed. Each step is filled only when the network said so.
class TxProgress extends StatelessWidget {
  const TxProgress({
    super.key,
    required this.status,
    this.confirmations,
    this.required,
    this.uncertain = false,
  });
  final TxStatus status;
  final int? confirmations;
  final int? required;

  /// It is not known whether the network received the transaction.
  final bool uncertain;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final failed = status == TxStatus.failed;
    final confirmed = status == TxStatus.confirmed;
    final included = confirmed || (confirmations ?? 0) > 0;
    final steps = <(String, bool, bool)>[
      (
        uncertain && !included ? l.txUncertain : l.txStepSent,
        !uncertain || included,
        false,
      ),
      if (failed)
        (l.txStepFailed, true, true)
      else ...[
        (l.txStepIncluded, included, false),
        (
          confirmed || confirmations == null || required == null
              ? l.txStepConfirmed
              : '${l.txStepConfirmed} · $confirmations/$required',
          confirmed,
          false,
        ),
      ],
    ];
    final current = failed ? -1 : steps.indexWhere((s) => !s.$2);
    return Semantics(
      liveRegion: true,
      container: true,
      child: Column(
        children: [
          for (final (i, (text, done, bad)) in steps.indexed)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 24,
                    child: Column(
                      children: [
                        _StepDot(done: done, bad: bad, active: i == current),
                        if (i < steps.length - 1)
                          Expanded(
                            child: AnimatedContainer(
                              duration: MvxMotion.of(context, MvxMotion.slow),
                              width: 2,
                              color: steps[i + 1].$2
                                  ? (steps[i + 1].$3
                                        ? MvxColors.danger
                                        : MvxColors.success)
                                  : MvxColors.surface3,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        top: 2,
                        bottom: i < steps.length - 1 ? 18 : 2,
                      ),
                      child: Text(
                        text,
                        style: TextStyle(
                          fontWeight: FontWeight.w500,
                          color: bad
                              ? MvxColors.danger
                              : done || i == current
                              ? MvxColors.text
                              : MvxColors.subtle,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _StepDot extends StatelessWidget {
  const _StepDot({required this.done, required this.bad, required this.active});
  final bool done;
  final bool bad;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = bad ? MvxColors.danger : MvxColors.success;
    if (active) {
      return const SizedBox.square(
        dimension: 24,
        child: Padding(
          padding: EdgeInsets.all(3),
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: MvxColors.warning,
          ),
        ),
      );
    }
    return AnimatedContainer(
      duration: MvxMotion.of(context, MvxMotion.base),
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done ? color.withValues(alpha: 0.18) : const Color(0x00FFFFFF),
        border: Border.all(color: done ? color : MvxColors.surface3),
      ),
      child: done
          ? Icon(
              bad ? Icons.close_rounded : Icons.check_rounded,
              size: 14,
              color: color,
            )
          : null,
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
