import 'dart:math' as math;

import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/models/year_recap.dart';
import 'package:material_ui/material_ui.dart';

/// Circle 1 from above: the C1 core and the C1 edge around the basket, the
/// stronger the color the more putts go in, and a dashed ring where nine of
/// ten do.
class YearRecapTarget extends StatelessWidget {
  const YearRecapTarget({super.key, required this.year});

  final YearRecap year;

  static const double _maxSize = 280;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    // The numbers are written out under it.
    return ExcludeSemantics(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxSize),
          child: AspectRatio(
            aspectRatio: 1,
            child: CustomPaint(
              painter: _TargetPainter(
                corePct: year.c1Core?.pct,
                edgePct: year.c1Edge?.pct,
                ninetyPctMeters: switch (year.ninetyPctDistance) {
                  null => null,
                  final distance when distance.isFeet =>
                    distance.value * 0.3048,
                  final distance => distance.value,
                },
                hit: colors.success,
                empty: colors.textPrimary.withValues(alpha: 0.08),
                line: colors.textPrimary,
                surface: colors.surface,
                basket: colors.primary,
                labelStyle: context.appText.bodySmall.copyWith(
                  fontWeight: FontWeight.bold,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TargetPainter extends CustomPainter {
  _TargetPainter({
    required this.corePct,
    required this.edgePct,
    required this.ninetyPctMeters,
    required this.hit,
    required this.empty,
    required this.line,
    required this.surface,
    required this.basket,
    required this.labelStyle,
  });

  /// Null without enough putts to say.
  final double? corePct;
  final double? edgePct;
  final double? ninetyPctMeters;
  final Color hit;
  final Color empty;
  final Color line;
  final Color surface;
  final Color basket;
  final TextStyle labelStyle;

  /// Where the bands start and end, in meters: half a meter to each side of the
  /// distances they are made of.
  static const double _coreStart = 4.5;
  static const double _edgeStart = 7.5;
  static const double _edgeEnd = 10.5;

  /// Scores the bands' color runs between.
  static const double _palePct = 30;
  static const double _strongPct = 95;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final meter = size.shortestSide / 2 / _edgeEnd;
    _band(canvas, center, meter, _coreStart, _edgeStart, corePct);
    _band(canvas, center, meter, _edgeStart, _edgeEnd, edgePct);

    if (ninetyPctMeters case final meters?) {
      _dashedCircle(canvas, center, meters * meter);
    }

    _label(canvas, center, meter * (_coreStart + _edgeStart) / 2, 'Core');
    _label(canvas, center, meter * (_edgeStart + _edgeEnd) / 2, 'Edge');
    _basket(canvas, center, meter * 2.9);
  }

  void _dashedCircle(Canvas canvas, Offset center, double radius) {
    const dashes = 40;
    const sweep = 2 * math.pi / dashes;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = line;
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        i * sweep,
        sweep * 0.6,
        false,
        paint,
      );
    }
  }

  void _band(
    Canvas canvas,
    Offset center,
    double meter,
    double from,
    double to,
    double? pct,
  ) {
    final strength = pct == null
        ? 0.0
        : ((pct - _palePct) / (_strongPct - _palePct)).clamp(0.0, 1.0);
    canvas.drawCircle(
      center,
      (from + to) / 2 * meter,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (to - from) * meter - 2
        ..color = pct == null
            ? empty
            : hit.withValues(alpha: 0.12 + 0.88 * strength),
    );
  }

  /// [text] on the top of the band [radius] out.
  void _label(Canvas canvas, Offset center, double radius, String text) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: labelStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    final middle = center - Offset(0, radius);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: middle,
          width: painter.width + 16,
          height: painter.height + 4,
        ),
        Radius.circular(painter.height),
      ),
      Paint()..color = surface,
    );
    painter
      ..paint(canvas, middle - painter.size.center(Offset.zero))
      ..dispose();
  }

  /// Seen from the side, as a basket is easier to recognize that way. [half] is
  /// half its height.
  void _basket(Canvas canvas, Offset center, double half) {
    Offset at(double x, double y) => center + Offset(x, y) * half;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = half * 0.06
      ..color = line;

    canvas.drawLine(at(0, -0.75), at(0, 1), stroke);
    for (final x in const [-0.42, -0.21, 0.21, 0.42]) {
      canvas.drawLine(at(x, -0.7), at(x * 0.25, 0.2), stroke);
    }
    final tray = Path()
      ..addPolygon([
        at(-0.62, 0.1),
        at(0.62, 0.1),
        at(0.5, 0.48),
        at(-0.5, 0.48),
      ], true);
    canvas
      ..drawPath(tray, Paint()..color = surface.withValues(alpha: 0.7))
      ..drawPath(tray, stroke);
    for (final x in const [-0.3, 0.0, 0.3]) {
      canvas.drawLine(at(x, 0.1), at(x * 0.85, 0.48), stroke);
    }
    final band = RRect.fromRectAndRadius(
      Rect.fromPoints(at(-0.5, -0.95), at(0.5, -0.68)),
      Radius.circular(half * 0.05),
    );
    canvas
      ..drawRRect(band, Paint()..color = basket)
      ..drawRRect(band, stroke);
  }

  @override
  bool shouldRepaint(_TargetPainter oldDelegate) =>
      corePct != oldDelegate.corePct ||
      edgePct != oldDelegate.edgePct ||
      ninetyPctMeters != oldDelegate.ninetyPctMeters ||
      surface != oldDelegate.surface;
}
