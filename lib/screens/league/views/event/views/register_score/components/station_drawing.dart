import 'dart:math' as math;

import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/screens/league/views/event/views/register_score/components/win_condition_sign_row.dart';
import 'package:dgputt/services/league/stations/station_guide_service.dart';
import 'package:material_ui/material_ui.dart';

/// Line drawing of the station: a player putting at the basket, with the
/// distance between them. An [elevatedBasket] stands on a tall pole, uphill
/// and downhill [ground] is a grassy hill, and an [obstacle] is a brick wall.
/// The [sign] in the top left corner says how the round is won.
class StationDrawing extends StatelessWidget {
  const StationDrawing({
    super.key,
    required this.distance,
    this.elevatedBasket = false,
    this.ground = StationGround.flat,
    this.obstacle = false,
    this.sign,
  });

  /// "7 m", or null to leave out the distance arrow.
  final String? distance;
  final bool elevatedBasket;
  final StationGround ground;
  final bool obstacle;
  final WinConditionSign? sign;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final _StationPainter painter = _StationPainter(
      ink: colors.textPrimary,
      accent: colors.primary,
      showDistance: distance != null,
      elevated: elevatedBasket,
      ground: ground,
      obstacle: obstacle,
      hasSign: sign != null,
    );
    final Rect bounds = painter.bounds;
    // The text below the drawing says the same to a screen reader.
    return ExcludeSemantics(
      child: AspectRatio(
        aspectRatio: bounds.width / bounds.height,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints box) {
            final double scale = box.maxWidth / bounds.width;
            return Stack(
              children: [
                Positioned.fill(child: CustomPaint(painter: painter)),
                if (sign != null)
                  Positioned(
                    left: 0,
                    top: 0,
                    // Short of an elevated basket.
                    width: (_StationPainter.signRight - bounds.left) * scale,
                    height: _StationPainter.signHeight * scale,
                    child: WinConditionSignRow(sign: sign!, unit: scale),
                  ),
                if (distance != null)
                  Positioned.fromRect(
                    rect: Rect.fromLTRB(
                      (_StationPainter.arrowLeft - bounds.left) * scale,
                      (_StationPainter.labelTop - bounds.top) * scale,
                      (_StationPainter.arrowRight - bounds.left) * scale,
                      (_StationPainter.labelBottom - bounds.top) * scale,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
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

/// Draws in its own units, scaled to the width. The lowest ground is at
/// [_ground].
class _StationPainter extends CustomPainter {
  const _StationPainter({
    required this.ink,
    required this.accent,
    required this.showDistance,
    required this.elevated,
    required this.ground,
    required this.obstacle,
    required this.hasSign,
  });

  final Color ink;
  final Color accent;
  final bool showDistance;
  final bool elevated;
  final StationGround ground;
  final bool obstacle;
  final bool hasSign;

  static const double _ground = 363;

  /// Height of a hill.
  static const double _hill = 130;

  /// Middle of the basket.
  static const double _basketX = 1005;

  /// How much higher an elevated basket hangs.
  static const double _raise = 231;

  static const double _wallLeft = 690;
  static const double _wallWidth = 100;
  static const double _brickHeight = 35;

  static const double arrowLeft = 396;
  static const double arrowRight = 961;
  static const double _arrowY = 412;
  static const double labelTop = 428;
  static const double labelBottom = 496;
  static const double signHeight = 108;
  static const double signRight = 900;

  double get _playerY => ground == StationGround.downhill ? -_hill : 0;
  double get _basketY => ground == StationGround.uphill ? -_hill : 0;

  /// Top of the wall and its rows of bricks: high enough to be in the way,
  /// and down to the lowest ground it stands on.
  (double, int) get _wall => switch ((ground, elevated)) {
    (StationGround.flat, false) => (83, 8),
    (StationGround.flat, true) => (13, 10),
    (StationGround.uphill, false) => (-40, 10),
    (StationGround.uphill, true) => (-75, 11),
    (StationGround.downhill, false) => (-22, 11),
    (StationGround.downhill, true) => (-57, 12),
  };

  Rect get bounds => Rect.fromLTRB(
    145,
    <double>[
      _playerY + 26,
      _basketY + 90 - (elevated ? _raise : 0),
      if (obstacle) _wall.$1 - 10,
      // The sign sits above the player and the wall.
      if (hasSign) _playerY + 26 - signHeight,
      if (hasSign && obstacle) _wall.$1 - 10 - signHeight,
    ].reduce(math.min),
    1093,
    showDistance ? labelBottom : 382,
  );

  @override
  void paint(Canvas canvas, Size size) {
    final Rect b = bounds;
    canvas.scale(size.width / b.width);
    canvas.translate(-b.left, -b.top);
    if (obstacle) _brickWall(canvas);
    canvas.drawPath(_groundLine(), _line(10));
    _grass(canvas);
    if (showDistance) {
      _arrow(
        canvas,
        const Offset(arrowLeft, _arrowY),
        const Offset(arrowRight, _arrowY),
      );
    }
    canvas.save();
    canvas.translate(0, _playerY);
    _player(canvas);
    _disc(canvas);
    canvas.restore();
    canvas.save();
    canvas.translate(0, _basketY);
    _basket(canvas);
    if (elevated) {
      _arrow(
        canvas,
        const Offset(_basketX + 56, 61),
        const Offset(_basketX + 56, 350),
      );
    }
    canvas.restore();
  }

  Path _groundLine() {
    const double top = _ground - _hill;
    final Path p = Path();
    switch (ground) {
      case StationGround.flat:
        p.moveTo(290, _ground);
      case StationGround.uphill:
        p
          ..moveTo(290, _ground)
          ..lineTo(420, _ground)
          ..cubicTo(600, _ground, 640, top, 820, top);
      case StationGround.downhill:
        p
          ..moveTo(290, top)
          ..lineTo(410, top)
          ..cubicTo(600, top, 640, _ground, 820, _ground);
    }
    return p..lineTo(1070, _ground + _basketY);
  }

  void _grass(Canvas canvas) {
    final List<Offset> tufts = switch (ground) {
      StationGround.flat => const <Offset>[Offset(480, 361), Offset(870, 361)],
      StationGround.uphill => const <Offset>[
        Offset(480, 358),
        Offset(870, 231),
      ],
      StationGround.downhill => const <Offset>[
        Offset(460, 234),
        Offset(870, 361),
      ],
    };
    final Path p = Path();
    for (final Offset(:double dx, :double dy) in tufts) {
      p
        ..moveTo(dx - 5, dy)
        ..quadraticBezierTo(dx - 8, dy - 18, dx - 22, dy - 26)
        ..moveTo(dx, dy)
        ..lineTo(dx, dy - 40)
        ..moveTo(dx + 5, dy)
        ..quadraticBezierTo(dx + 8, dy - 18, dx + 22, dy - 26);
    }
    canvas.drawPath(p, _line(7));
  }

  void _brickWall(Canvas canvas) {
    final (double top, int rows) = _wall;
    const double right = _wallLeft + _wallWidth;
    const double middle = _wallLeft + _wallWidth / 2;
    const double quarter = _wallWidth / 4;
    Rect row(int i, double left, double right) => Rect.fromLTRB(
      left,
      top + i * _brickHeight,
      right,
      top + (i + 1) * _brickHeight,
    );
    canvas.save();
    // Follow the hill: nothing below the ground.
    canvas.clipPath(
      _groundLine()
        ..lineTo(1070, top - 20)
        ..lineTo(290, top - 20)
        ..close(),
    );
    final Paint yellow = Paint()..color = accent;
    canvas
      ..drawRect(row(1, middle - quarter, middle + quarter), yellow)
      ..drawRect(row(4, _wallLeft, middle), yellow)
      ..drawRect(row(6, middle, right), yellow);
    final Path joints = Path();
    for (int i = 0; i < rows; i++) {
      final Rect r = row(i, _wallLeft, right);
      if (i > 0) {
        joints
          ..moveTo(r.left, r.top)
          ..lineTo(r.right, r.top);
      }
      for (final double x in <double>[
        if (i.isEven)
          middle
        else ...<double>[middle - quarter, middle + quarter],
      ]) {
        joints
          ..moveTo(x, r.top)
          ..lineTo(x, r.bottom);
      }
    }
    canvas
      ..drawPath(joints, _line(6))
      ..drawRect(
        Rect.fromLTRB(_wallLeft, top, right, top + rows * _brickHeight),
        _line(10),
      )
      ..restore();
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
    // Aimed at the basket.
    final double degrees =
        (elevated ? 11 : 0) +
        switch (ground) {
          StationGround.flat => 0,
          StationGround.uphill => 13,
          StationGround.downhill => -9,
        };
    canvas.translate(579, 93 - degrees * 1.6);
    canvas.rotate(-degrees * math.pi / 180);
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
      old.elevated != elevated ||
      old.ground != ground ||
      old.obstacle != obstacle ||
      old.hasSign != hasSign;
}
