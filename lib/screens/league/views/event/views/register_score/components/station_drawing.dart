import 'dart:math' as math;

import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:material_ui/material_ui.dart';

/// Line drawing of the station: a player putting at the basket, with the
/// distance between them. An [elevatedBasket] stands on a tall pole.
class StationDrawing extends StatelessWidget {
  const StationDrawing({
    super.key,
    required this.distance,
    this.elevatedBasket = false,
  });

  /// "7 m", or null to leave out the distance arrow.
  final String? distance;
  final bool elevatedBasket;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final Rect bounds = _StationPainter.bounds(elevated: elevatedBasket);
    // The text below the drawing says the same to a screen reader.
    return ExcludeSemantics(
      child: AspectRatio(
        aspectRatio: bounds.width / bounds.height,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints box) {
            final double scale = box.maxWidth / bounds.width;
            return Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _StationPainter(
                      ink: colors.textPrimary,
                      accent: colors.primary,
                      showDistance: distance != null,
                      elevated: elevatedBasket,
                    ),
                  ),
                ),
                if (distance != null)
                  // On top of the arrow, between the player and the basket.
                  Positioned.fromRect(
                    rect: Rect.fromLTRB(
                      (_StationPainter.arrowLeft + 30 - bounds.left) * scale,
                      (_StationPainter.labelTop - bounds.top) * scale,
                      (_StationPainter.arrowRight - 30 - bounds.left) * scale,
                      (_StationPainter.labelBottom - bounds.top) * scale,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.bottomCenter,
                      child: AppText.heading2(distance!),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Draws in its own units, scaled to the width. The ground is at [_ground].
class _StationPainter extends CustomPainter {
  const _StationPainter({
    required this.ink,
    required this.accent,
    required this.showDistance,
    required this.elevated,
  });

  final Color ink;
  final Color accent;
  final bool showDistance;
  final bool elevated;

  static const double _ground = 363;

  /// Middle of the basket.
  static const double _basketX = 1005;

  /// How much higher an elevated basket hangs.
  static const double _raise = 231;

  static const double arrowLeft = 396;
  static const double arrowRight = 961;
  static const double labelTop = 250;
  static const double labelBottom = 345;

  static Rect bounds({required bool elevated}) =>
      Rect.fromLTRB(145, elevated ? 90 - _raise : 26, 1093, 382);

  @override
  void paint(Canvas canvas, Size size) {
    final Rect b = bounds(elevated: elevated);
    canvas.scale(size.width / b.width);
    canvas.translate(-b.left, -b.top);
    _player(canvas);
    _disc(canvas);
    _basket(canvas);
    if (showDistance) {
      _arrow(
        canvas,
        const Offset(arrowLeft, _ground),
        const Offset(arrowRight, _ground),
      );
    }
    if (elevated) {
      _arrow(
        canvas,
        const Offset(_basketX + 56, 61),
        const Offset(_basketX + 56, 353),
      );
    }
  }

  Paint _line(double width) => Paint()
    ..color = ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  void _player(Canvas canvas) {
    final Path p = Path()
      // Head and cap.
      ..addOval(Rect.fromCircle(center: const Offset(361, 72), radius: 35))
      ..moveTo(327, 70)
      ..lineTo(419, 51)
      // Back arm.
      ..moveTo(336, 118)
      ..cubicTo(312, 118, 268, 137, 250, 146)
      ..cubicTo(240, 151, 232, 163, 225, 174)
      // Body.
      ..moveTo(336, 118)
      ..lineTo(292, 194)
      ..lineTo(340, 229)
      ..lineTo(370, 129)
      // Throwing arm and hand.
      ..lineTo(484, 103)
      ..lineTo(508, 95)
      ..moveTo(484, 103)
      ..lineTo(514, 110)
      // Back leg.
      ..moveTo(292, 194)
      ..quadraticBezierTo(262, 235, 248, 249)
      ..lineTo(185, 265)
      ..lineTo(167, 266)
      ..lineTo(154, 290)
      // Front leg.
      ..moveTo(340, 229)
      ..lineTo(361, 269)
      ..lineTo(334, 360)
      ..lineTo(373, 360);
    canvas.drawPath(p, _line(12));
  }

  void _disc(Canvas canvas) {
    canvas.save();
    canvas.translate(579, elevated ? 69 : 93);
    // Aimed up at an elevated basket.
    if (elevated) canvas.rotate(-11 * math.pi / 180);
    _filled(
      canvas,
      Path()
        ..addOval(Rect.fromCenter(center: Offset.zero, width: 73, height: 18)),
      6,
    );
    canvas.restore();
  }

  void _basket(Canvas canvas) {
    canvas.save();
    canvas.translate(_basketX, 0);
    canvas.drawLine(
      const Offset(-19, _ground),
      const Offset(25, _ground),
      _line(10),
    );
    canvas.drawLine(
      Offset(0, elevated ? 280 - _raise : 280),
      const Offset(0, _ground - 4),
      _line(13),
    );
    if (elevated) canvas.translate(0, -_raise);
    for (final (double top, double bottom) in const <(double, double)>[
      (-61, -31),
      (-34, -13),
      (0, 0),
      (34, 13),
      (61, 31),
    ]) {
      _chain(canvas, Offset(top, 127), Offset(bottom, 222));
    }
    _filled(
      canvas,
      Path()..addRRect(
        RRect.fromLTRBR(-70, 100, 70, 127, const Radius.circular(6)),
      ),
      7,
    );
    final Path tray = Path()
      ..moveTo(-77, 224)
      ..lineTo(77, 224)
      ..lineTo(65, 274)
      ..lineTo(-65, 274)
      ..close();
    for (final (double top, double bottom) in const <(double, double)>[
      (-57, -48),
      (-30, -23),
      (0, 0),
      (30, 23),
      (57, 48),
    ]) {
      tray
        ..moveTo(top, 224)
        ..lineTo(bottom, 274);
    }
    canvas.drawPath(tray, _line(7));
    canvas.restore();
  }

  /// Links from [from] to [to]: ovals joined by short lines.
  void _chain(Canvas canvas, Offset from, Offset to) {
    const int links = 5;
    final Offset way = to - from;
    final double step = way.distance / links;
    canvas.save();
    canvas.translate(from.dx, from.dy);
    canvas.rotate(way.direction - math.pi / 2);
    final Path p = Path();
    for (int i = 0; i < links; i++) {
      final double y = i * step;
      p
        ..moveTo(0, y)
        ..lineTo(0, y + step * 0.35)
        ..addRRect(
          RRect.fromLTRBR(
            -4,
            y + step * 0.35,
            4,
            y + step,
            const Radius.circular(4),
          ),
        );
    }
    canvas.drawPath(p, _line(3.5));
    canvas.restore();
  }

  void _filled(Canvas canvas, Path path, double width) {
    canvas.drawPath(path, Paint()..color = accent);
    canvas.drawPath(path, _line(width));
  }

  /// Line from [a] to [b] with a solid head at each end.
  void _arrow(Canvas canvas, Offset a, Offset b) {
    const double length = 22;
    const double half = 16;
    final Offset along = (b - a) / (b - a).distance;
    final Offset across = Offset(-along.dy, along.dx);
    canvas.drawLine(a + along * length, b - along * length, _line(7));
    final Path heads = Path();
    for (final (Offset tip, Offset back) in <(Offset, Offset)>[
      (a, along * length),
      (b, along * -length),
    ]) {
      heads.addPolygon(<Offset>[
        tip,
        tip + back + across * half,
        tip + back - across * half,
      ], true);
    }
    canvas.drawPath(heads, Paint()..color = ink);
  }

  @override
  bool shouldRepaint(_StationPainter old) =>
      old.ink != ink ||
      old.accent != accent ||
      old.showDistance != showDistance ||
      old.elevated != elevated;
}
