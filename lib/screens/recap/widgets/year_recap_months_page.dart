import 'dart:math' as math;

import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/year_recap.dart';
import 'package:dgputt/screens/recap/widgets/year_recap_parts.dart';
import 'package:dgputt/utils/recap_format.dart';
import 'package:material_ui/material_ui.dart';

/// Putts per month as bars, with the top month picked out, and how well they
/// went as a line over them.
class YearRecapMonthsPage extends StatelessWidget {
  const YearRecapMonthsPage({super.key, required this.year});

  final YearRecap year;

  static const double _chartHeight = 200;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final lineColor = context.gameColors.twenty;
    final top = year.monthPutts[year.topMonth - 1];
    final best = year.bestMonth;
    final pctName = year.isMonthPctC1x ? 'C1X' : 'hit rate';
    final hasLine = year.monthPcts.nonNulls.length > 1;
    return YearRecapPage(
      title: 'Month by month',
      children: [
        YearRecapPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 16,
                children: [
                  _legend('Putts', colors.ctaPrimary, height: 10, width: 10),
                  if (hasLine)
                    _legend(
                      year.isMonthPctC1x ? 'C1X' : 'Hit rate',
                      lineColor,
                      height: 3,
                      width: 16,
                    ),
                ],
              ),
              const VerticalGap.small(),
              SizedBox(
                height: _chartHeight,
                child: CustomPaint(
                  foregroundPainter: hasLine
                      ? _LinePainter(
                          pcts: year.monthPcts,
                          best: best?.month,
                          color: lineColor,
                          halo: colors.surface,
                          labelStyle: context.appText.bodySmall.copyWith(
                            color: colors.textPrimary,
                            fontWeight: FontWeight.bold,
                          ),
                        )
                      : null,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final (i, putts) in year.monthPutts.indexed)
                        Expanded(child: _bar(context, i + 1, putts, top)),
                    ],
                  ),
                ),
              ),
              const VerticalGap.tiny(),
              ExcludeSemantics(
                child: Row(
                  children: [
                    for (var month = 1; month <= 12; month++)
                      Expanded(
                        child: AppText.label(
                          recapMonthName(month)[0],
                          textAlign: TextAlign.center,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        YearRecapStatRow(
          stats: [
            YearRecapStat(
              value: recapMonthName(year.topMonth),
              label: 'most putts, ${recapNumber(top)}',
            ),
            if (best != null)
              YearRecapStat(
                value: recapMonthName(best.month),
                label: 'best $pctName, ${best.pct.round()}%',
              ),
          ],
        ),
      ],
    );
  }

  Widget _bar(BuildContext context, int month, int putts, int top) {
    final colors = context.appColors;
    final pct = year.monthPcts.elementAtOrNull(month - 1);
    final pctText = pct == null
        ? ''
        : ', ${pct.round()}% ${year.isMonthPctC1x ? 'C1X' : 'hits'}';
    return Semantics(
      label: '${recapMonthName(month)}: $putts putts$pctText',
      child: Container(
        height: top == 0 ? 0 : _chartHeight * putts / top,
        margin: const EdgeInsets.symmetric(horizontal: 3),
        decoration: BoxDecoration(
          color: month == year.topMonth ? colors.primary : colors.ctaPrimary,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
        ),
      ),
    );
  }

  Widget _legend(
    String text,
    Color color, {
    required double height,
    required double width,
  }) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        height: height,
        width: width,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      const HorizontalGap.small(),
      AppText.bodySmall(text),
    ],
  );
}

/// The months' percentages as a line, on a scale of its own: only the best is
/// written out, and what the line shows is how the year went.
class _LinePainter extends CustomPainter {
  _LinePainter({
    required this.pcts,
    required this.best,
    required this.color,
    required this.halo,
    required this.labelStyle,
  });

  final List<double?> pcts;

  /// The month to write out, 1-12.
  final int? best;
  final Color color;

  /// Keeps the line apart from the bars.
  final Color halo;
  final TextStyle labelStyle;

  /// Points from the bottom of the scale to its top, at least. A year that
  /// hardly moved should look like one.
  static const double _minSpan = 20;

  @override
  void paint(Canvas canvas, Size size) {
    final values = pcts.nonNulls;
    final low = values.reduce(math.min);
    final high = values.reduce(math.max);
    final span = math.max(high - low, _minSpan);
    final bottom = (low + high - span) / 2;

    final points = <int, Offset>{
      for (final (i, pct) in pcts.indexed)
        if (pct != null)
          i + 1: Offset(
            size.width * (i + 0.5) / pcts.length,
            size.height * (0.8 - 0.62 * (pct - bottom) / span),
          ),
    };
    final line = Path()..addPolygon(points.values.toList(), false);
    Paint stroke(Color color, double width) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = width
      ..color = color;
    canvas
      ..drawPath(line, stroke(halo, 6))
      ..drawPath(line, stroke(color, 3));
    for (final MapEntry(key: month, value: point) in points.entries) {
      final radius = month == best ? 6.0 : 3.5;
      canvas
        ..drawCircle(point, radius + 1.5, Paint()..color = halo)
        ..drawCircle(point, radius, Paint()..color = color);
    }

    final labelled = points[best];
    if (labelled == null) return;
    final label = TextPainter(
      text: TextSpan(text: '${pcts[best! - 1]!.round()}%', style: labelStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    final box = Rect.fromCenter(
      center: Offset(
        labelled.dx.clamp(
          label.width / 2 + 4,
          size.width - label.width / 2 - 4,
        ),
        labelled.dy - 10 - label.height / 2 - 2,
      ),
      width: label.width + 8,
      height: label.height + 2,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, const Radius.circular(4)),
      Paint()..color = halo,
    );
    label
      ..paint(canvas, box.topLeft + const Offset(4, 1))
      ..dispose();
  }

  @override
  bool shouldRepaint(_LinePainter oldDelegate) =>
      pcts != oldDelegate.pcts || halo != oldDelegate.halo;
}
