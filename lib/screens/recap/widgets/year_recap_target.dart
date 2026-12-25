import 'dart:math' as math;

import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/models/year_recap.dart';
import 'package:material_ui/material_ui.dart';

/// Circle 1 from above: the C1 core and the C1 edge around the basket, the
/// stronger the color the more putts go in, and a dotted ring where nine of
/// ten do.
class YearRecapTarget extends StatelessWidget {
  const YearRecapTarget({super.key, required this.year});

  final YearRecap year;

  static const double _maxSize = 280;

  /// Diameter of the dots in the ring at the 90% distance.
  static const double dotSize = 3.5;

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
      _dottedCircle(canvas, center, meters * meter);
    }

    _label(canvas, center, meter * (_coreStart + _edgeStart) / 2, 'Core');
    _label(canvas, center, meter * (_edgeStart + _edgeEnd) / 2, 'Edge');
    _basket(canvas, center, meter * 3.3);
  }

  void _dottedCircle(Canvas canvas, Offset center, double radius) {
    final dots = (2 * math.pi * radius / 8).round();
    final paint = Paint()..color = line;
    for (var i = 0; i < dots; i++) {
      canvas.drawCircle(
        center + Offset.fromDirection(i / dots * 2 * math.pi, radius),
        YearRecapTarget.dotSize / 2,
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
        ..strokeWidth = (to - from) * meter - 6
        ..color = pct == null
            ? empty
            : hit.withValues(alpha: 0.15 + 0.7 * strength),
    );
  }

  /// [text] on the top of the band [radius] out.
  void _label(Canvas canvas, Offset center, double radius, String text) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: labelStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    painter
      ..paint(
        canvas,
        center - Offset(0, radius) - painter.size.center(Offset.zero),
      )
      ..dispose();
  }

  /// A basket in as few flat shapes as still make one: band, chains, tray and
  /// pole. [half] is half its height.
  void _basket(Canvas canvas, Offset center, double half) {
    Offset at(double x, double y) => center + Offset(x, y) * half;
    Paint stroke(double width) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = half * width
      ..color = line;

    canvas.drawLine(at(0, -0.8), at(0, 0.96), stroke(0.07));
    // Hanging from the band, and gathering at the pole.
    for (final x in const [-0.44, -0.23, 0.23, 0.44]) {
      final top = at(x, -0.7);
      final sag = at(x * 0.82, -0.12);
      final end = at(x * 0.18, 0.2);
      canvas.drawPath(
        Path()
          ..moveTo(top.dx, top.dy)
          ..quadraticBezierTo(sag.dx, sag.dy, end.dx, end.dy),
        stroke(0.03),
      );
    }
    canvas
      ..drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromPoints(at(-0.62, 0.16), at(0.62, 0.46)),
          topLeft: Radius.circular(half * 0.04),
          topRight: Radius.circular(half * 0.04),
          bottomLeft: Radius.circular(half * 0.26),
          bottomRight: Radius.circular(half * 0.26),
        ),
        Paint()..color = line,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromPoints(at(-0.54, -0.96), at(0.54, -0.7)),
          Radius.circular(half * 0.06),
        ),
        Paint()..color = basket,
      );
  }

  @override
  bool shouldRepaint(_TargetPainter oldDelegate) =>
      corePct != oldDelegate.corePct ||
      edgePct != oldDelegate.edgePct ||
      ninetyPctMeters != oldDelegate.ninetyPctMeters ||
      surface != oldDelegate.surface;
}
