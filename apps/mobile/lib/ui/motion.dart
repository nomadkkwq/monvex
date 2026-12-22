import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The one set of durations and curves used by the app.
///
/// Every animation goes through [of], so "Reduce Motion" (iOS) and "Remove animations" (Android) turn it
/// off. `MonvexApp` maps both system settings to [MediaQueryData.disableAnimations].
abstract final class MvxMotion {
  /// Feedback under the finger.
  static const fast = Duration(milliseconds: 120);

  /// Something on the screen changes.
  static const base = Duration(milliseconds: 220);

  /// A sheet or a chart arrives.
  static const slow = Duration(milliseconds: 340);

  static const enter = Curves.easeOutCubic;
  static const exit = Curves.easeInCubic;

  static bool reduced(BuildContext context) =>
      MediaQuery.disableAnimationsOf(context);

  static Duration of(BuildContext context, Duration d) =>
      reduced(context) ? Duration.zero : d;
}

/// Vibration for moments that matter. The phone's own setting can turn it off.
abstract final class Haptics {
  static void select() => HapticFeedback.selectionClick();
  static void press() => HapticFeedback.lightImpact();
  static void success() => HapticFeedback.successNotification();
  static void warning() => HapticFeedback.warningNotification();
  static void error() => HapticFeedback.errorNotification();
}

/// Shrinks its child slightly while a finger is on it. Only listens, so taps reach the child unchanged.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.scale = 0.96});
  final Widget child;
  final double scale;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => _set(true),
    onPointerUp: (_) => _set(false),
    onPointerCancel: (_) => _set(false),
    child: AnimatedScale(
      scale: _down && !MvxMotion.reduced(context) ? widget.scale : 1,
      duration: MvxMotion.fast,
      curve: MvxMotion.enter,
      child: widget.child,
    ),
  );
}

/// Fades a block in and lifts it a few pixels when it first appears. [order] staggers neighbours.
/// The child is laid out and can be tapped from the first frame.
class Reveal extends StatefulWidget {
  const Reveal({super.key, required this.child, this.order = 0});
  final Widget child;
  final int order;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  static const _step = 40;
  late final int _delay = widget.order.clamp(0, 8) * _step;
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: MvxMotion.slow + Duration(milliseconds: _delay),
  );
  late final Animation<double> _t = CurvedAnimation(
    parent: _c,
    curve: Interval(
      _delay / _c.duration!.inMilliseconds,
      1,
      curve: MvxMotion.enter,
    ),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MvxMotion.reduced(context)) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _t,
    child: AnimatedBuilder(
      animation: _t,
      builder: (_, child) => Transform.translate(
        offset: Offset(0, 10 * (1 - _t.value)),
        child: child,
      ),
      child: widget.child,
    ),
  );
}

/// Text of an amount. A new value replaces the old one at once and fades in: the number never counts
/// through values that were not true. A change of [value] tints the text for a moment.
class AmountText extends StatefulWidget {
  const AmountText(
    this.text, {
    super.key,
    this.value,
    this.style,
    this.textAlign,
  });
  final String text;
  final num? value;
  final TextStyle? style;
  final TextAlign? textAlign;

  @override
  State<AmountText> createState() => _AmountTextState();
}

class _AmountTextState extends State<AmountText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
    value: 1,
  );
  Color? _tint;

  @override
  void didUpdateWidget(AmountText old) {
    super.didUpdateWidget(old);
    if (old.text == widget.text) return;
    final a = old.value, b = widget.value;
    _tint = a == null || b == null || a == b
        ? null
        : b > a
        ? const Color(0xFF3DD68C)
        : const Color(0xFFFF5D5D);
    if (!MvxMotion.reduced(context)) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(widget.style);
    return AnimatedBuilder(
      animation: _c,
      builder: (_, _) {
        final fade = const Interval(
          0,
          0.3,
          curve: MvxMotion.enter,
        ).transform(_c.value);
        final tint = _tint == null || _c.isCompleted
            ? style.color
            : Color.lerp(
                _tint,
                style.color,
                const Interval(0.4, 1).transform(_c.value),
              );
        return Opacity(
          opacity: 0.35 + 0.65 * fade,
          child: Text(
            widget.text,
            textAlign: widget.textAlign,
            style: style.copyWith(color: tint),
          ),
        );
      },
    );
  }
}

/// Bottom sheet with the app's timing.
Future<T?> showMvxSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  bool useSafeArea = false,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: isScrollControlled,
  useSafeArea: useSafeArea,
  sheetAnimationStyle: AnimationStyle(
    duration: MvxMotion.of(context, MvxMotion.slow),
    reverseDuration: MvxMotion.of(context, MvxMotion.base),
    curve: MvxMotion.enter,
    reverseCurve: MvxMotion.exit,
  ),
  builder: builder,
);

/// Content of the tab that was just opened fades in; the tab itself switches immediately.
class TabFade extends StatefulWidget {
  const TabFade({super.key, required this.index, required this.children});
  final int index;
  final List<Widget> children;

  @override
  State<TabFade> createState() => _TabFadeState();
}

class _TabFadeState extends State<TabFade> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: MvxMotion.base,
    value: 1,
  );

  @override
  void didUpdateWidget(TabFade old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index && !MvxMotion.reduced(context)) {
      _c.forward(from: 0.3);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: CurvedAnimation(parent: _c, curve: MvxMotion.enter),
    child: IndexedStack(
      index: widget.index,
      sizing: StackFit.expand,
      children: [
        for (final (i, child) in widget.children.indexed)
          // Hidden tabs do no animation work and take no part in Hero flights.
          TickerMode(
            enabled: i == widget.index,
            child: HeroMode(enabled: i == widget.index, child: child),
          ),
      ],
    ),
  );
}

enum ResultTone { success, waiting, failure }

/// Large result mark. The stroke is drawn once; the phone vibrates to match the result.
class ResultMark extends StatefulWidget {
  const ResultMark(this.tone, {super.key, this.size = 84});
  final ResultTone tone;
  final double size;

  @override
  State<ResultMark> createState() => _ResultMarkState();
}

class _ResultMarkState extends State<ResultMark>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    switch (widget.tone) {
      case ResultTone.success:
        Haptics.success();
      case ResultTone.waiting:
        Haptics.warning();
      case ResultTone.failure:
        Haptics.error();
    }
    if (MvxMotion.reduced(context)) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Center(
      child: CustomPaint(
        size: Size.square(widget.size),
        painter: _MarkPainter(
          CurvedAnimation(parent: _c, curve: MvxMotion.enter),
          widget.tone,
        ),
      ),
    ),
  );
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.t, this.tone) : super(repaint: t);
  final Animation<double> t;
  final ResultTone tone;

  @override
  void paint(Canvas canvas, Size size) {
    final color = switch (tone) {
      ResultTone.success => const Color(0xFF3DD68C),
      ResultTone.waiting => const Color(0xFFF5B53D),
      ResultTone.failure => const Color(0xFFFF5D5D),
    };
    final s = size.width;
    final c = Offset(s / 2, s / 2);
    canvas
      ..drawCircle(c, s / 2, Paint()..color = color.withValues(alpha: 0.10))
      ..drawCircle(c, s * 0.36, Paint()..color = color.withValues(alpha: 0.16));
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.06
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final path = Path();
    switch (tone) {
      case ResultTone.success:
        path
          ..moveTo(s * 0.35, s * 0.51)
          ..lineTo(s * 0.46, s * 0.62)
          ..lineTo(s * 0.66, s * 0.40);
      case ResultTone.waiting:
        path
          ..moveTo(s * 0.50, s * 0.34)
          ..lineTo(s * 0.50, s * 0.51)
          ..lineTo(s * 0.61, s * 0.58);
      case ResultTone.failure:
        path
          ..moveTo(s * 0.39, s * 0.39)
          ..lineTo(s * 0.61, s * 0.61)
          ..moveTo(s * 0.61, s * 0.39)
          ..lineTo(s * 0.39, s * 0.61);
    }
    for (final m in path.computeMetrics()) {
      canvas.drawPath(m.extractPath(0, m.length * t.value), stroke);
    }
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.tone != tone;
}
