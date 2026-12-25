import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../config/constants.dart';
import '../core/market/market.dart';
import 'format.dart';
import 'motion.dart';
import 'theme.dart';
import 'widgets.dart';

/// Line of one value over time. Drag along it to read the value at a moment.
class PriceChart extends StatefulWidget {
  const PriceChart({
    super.key,
    required this.series,
    required this.range,
    required this.fiat,
    this.height = 150,
    this.masked = false,
  });
  final PriceSeries series;
  final ChartRange range;
  final Fiat fiat;
  final double height;

  /// Keeps the shape and hides every number (the "hide balance" switch).
  final bool masked;

  @override
  State<PriceChart> createState() => _PriceChartState();
}

class _PriceChartState extends State<PriceChart>
    with SingleTickerProviderStateMixin {
  late final AnimationController _draw = AnimationController(
    vsync: this,
    duration: MvxMotion.slow,
  );
  final _picked = ValueNotifier<int?>(null);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_draw.value == 0) _start();
  }

  @override
  void didUpdateWidget(PriceChart old) {
    super.didUpdateWidget(old);
    if (!identical(old.series, widget.series)) {
      _picked.value = null;
      if (old.range != widget.range) _start();
    }
  }

  void _start() {
    if (MvxMotion.reduced(context)) {
      _draw.value = 1;
    } else {
      _draw.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _draw.dispose();
    _picked.dispose();
    super.dispose();
  }

  void _pick(double x, double width) {
    final pts = widget.series.points;
    final from = pts.first.time, to = pts.last.time;
    final t = from + (to - from) * (x / width).clamp(0.0, 1.0);
    var lo = 0, hi = pts.length - 1;
    while (lo < hi) {
      final mid = (lo + hi) ~/ 2;
      if (pts[mid].time < t) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    if (lo > 0 && t - pts[lo - 1].time < pts[lo].time - t) lo--;
    if (_picked.value != lo) {
      _picked.value = lo;
      Haptics.select();
    }
  }

  String _money(double v) =>
      widget.masked ? '••••' : formatFiat(v, widget.fiat, context.localeTag);

  String _when(int ms) {
    final t = DateTime.fromMillisecondsSinceEpoch(ms);
    final locale = context.localeTag;
    try {
      return switch (widget.range) {
        ChartRange.day => DateFormat.Hm(locale).format(t),
        ChartRange.week => DateFormat.MMMd(locale).add_Hm().format(t),
        ChartRange.month => DateFormat.MMMd(locale).format(t),
        ChartRange.year => DateFormat.yMMMd(locale).format(t),
      };
    } catch (_) {
      return formatDateTime(t, locale);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final pts = widget.series.points;
    final values = pts.map((p) => p.value);
    final low = values.reduce(math.min), high = values.reduce(math.max);
    const note = TextStyle(
      color: MvxColors.muted,
      fontSize: 12,
      fontFeatures: tabularFigures,
    );
    return Semantics(
      container: true,
      label: l.chartSummary(
        rangeLabel(context, widget.range),
        _money(pts.first.value),
        _money(pts.last.value),
        _money(low),
        _money(high),
      ),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 20,
            child: ValueListenableBuilder(
              valueListenable: _picked,
              builder: (_, i, _) => Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: i == null
                    ? [
                        Flexible(
                          child: Text(
                            '${l.chartLow} ${_money(low)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: note,
                          ),
                        ),
                        Flexible(
                          child: Text(
                            '${l.chartHigh} ${_money(high)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: note,
                          ),
                        ),
                      ]
                    : [
                        Flexible(
                          child: Text(
                            _money(pts[i].value),
                            maxLines: 1,
                            style: note.copyWith(
                              color: MvxColors.text,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(_when(pts[i].time), style: note),
                      ],
              ),
            ),
          ),
          const SizedBox(height: MvxSpace.sm),
          // The chart keeps its direction in right-to-left languages: time always runs left to right.
          LayoutBuilder(
            builder: (_, box) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => _pick(d.localPosition.dx, box.maxWidth),
              onTapUp: (_) => _picked.value = null,
              onTapCancel: () => _picked.value = null,
              onHorizontalDragStart: (d) =>
                  _pick(d.localPosition.dx, box.maxWidth),
              onHorizontalDragUpdate: (d) =>
                  _pick(d.localPosition.dx, box.maxWidth),
              onHorizontalDragEnd: (_) => _picked.value = null,
              onHorizontalDragCancel: () => _picked.value = null,
              child: RepaintBoundary(
                child: CustomPaint(
                  size: Size(box.maxWidth, widget.height),
                  painter: _LinePainter(pts, low, high, _draw),
                  foregroundPainter: _CursorPainter(pts, low, high, _picked),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String rangeLabel(BuildContext context, ChartRange r) => switch (r) {
  ChartRange.day => context.l10n.homeRange1D,
  ChartRange.week => context.l10n.homeRange1W,
  ChartRange.month => context.l10n.homeRange1M,
  ChartRange.year => context.l10n.homeRange1Y,
};

/// Room for the end marker and its ring.
const _pad = 6.0;

Offset _place(
  PricePoint p,
  List<PricePoint> all,
  double low,
  double high,
  Size s,
) {
  final span = all.last.time - all.first.time;
  final x = span == 0 ? 0.0 : (p.time - all.first.time) / span;
  final y = high == low ? 0.5 : (p.value - low) / (high - low);
  return Offset(
    _pad + x * (s.width - 2 * _pad),
    s.height - _pad - y * (s.height - 2 * _pad),
  );
}

void _dot(Canvas canvas, Offset at) => canvas
  ..drawCircle(at, 6, Paint()..color = MvxColors.surface)
  ..drawCircle(at, 4, Paint()..color = MvxColors.accent);

class _LinePainter extends CustomPainter {
  _LinePainter(this.points, this.low, this.high, this.progress)
    : super(repaint: progress);
  final List<PricePoint> points;
  final double low;
  final double high;
  final Animation<double> progress;

  Size? _size;
  late Path _line;
  late Path _area;

  void _build(Size size) {
    if (_size == size) return;
    _size = size;
    _line = Path();
    for (final (i, p) in points.indexed) {
      final o = _place(p, points, low, high, size);
      i == 0 ? _line.moveTo(o.dx, o.dy) : _line.lineTo(o.dx, o.dy);
    }
    _area = Path.from(_line)
      ..lineTo(size.width - _pad, size.height)
      ..lineTo(_pad, size.height)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    _build(size);
    final t = MvxMotion.enter.transform(progress.value);
    canvas
      ..save()
      ..clipRect(Rect.fromLTWH(0, 0, size.width * t, size.height))
      ..drawPath(
        _area,
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0x2BFF5B37), Color(0x00FF5B37)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ).createShader(Offset.zero & size),
      )
      ..drawPath(
        _line,
        Paint()
          ..color = MvxColors.accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      )
      ..restore();
    if (progress.isCompleted) {
      _dot(canvas, _place(points.last, points, low, high, size));
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) => !identical(old.points, points);
}

class _CursorPainter extends CustomPainter {
  _CursorPainter(this.points, this.low, this.high, this.picked)
    : super(repaint: picked);
  final List<PricePoint> points;
  final double low;
  final double high;
  final ValueNotifier<int?> picked;

  @override
  void paint(Canvas canvas, Size size) {
    final i = picked.value;
    if (i == null || i >= points.length) return;
    final at = _place(points[i], points, low, high, size);
    canvas.drawLine(
      Offset(at.dx, 0),
      Offset(at.dx, size.height),
      Paint()
        ..color = MvxColors.subtle
        ..strokeWidth = 1,
    );
    _dot(canvas, at);
  }

  @override
  bool shouldRepaint(_CursorPainter old) => !identical(old.points, points);
}

/// 24h / Week / Month / Year.
class RangePicker extends StatelessWidget {
  const RangePicker({super.key, required this.value, required this.onChanged});
  final ChartRange value;
  final ValueChanged<ChartRange> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final r in ChartRange.values)
        Expanded(
          child: Semantics(
            button: true,
            selected: r == value,
            child: InkWell(
              borderRadius: BorderRadius.circular(MvxRadius.small),
              onTap: () {
                if (r == value) return;
                Haptics.select();
                onChanged(r);
              },
              child: AnimatedContainer(
                duration: MvxMotion.of(context, MvxMotion.base),
                curve: MvxMotion.enter,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: r == value
                      ? const Color(0x14FFFFFF)
                      : const Color(0x00FFFFFF),
                  borderRadius: BorderRadius.circular(MvxRadius.small),
                ),
                child: Text(
                  rangeLabel(context, r),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: r == value ? MvxColors.text : MvxColors.muted,
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}
