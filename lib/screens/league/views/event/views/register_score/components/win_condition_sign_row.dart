import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/services/league/stations/station_guide_service.dart';
import 'package:material_ui/material_ui.dart';

/// The win condition's symbol and text in the station drawing, or the word
/// of a Survival as letter tiles.
class WinConditionSignRow extends StatelessWidget {
  const WinConditionSignRow({
    super.key,
    required this.sign,
    required this.unit,
  });

  final WinConditionSign sign;

  /// Size of one of the drawing's units, so lines match the player's.
  final double unit;

  @override
  Widget build(BuildContext context) {
    if (sign.symbol == WinConditionSymbol.word) {
      return Row(
        children: [
          for (final String letter in sign.text.split(''))
            _tile(context, letter),
        ],
      );
    }
    return Row(
      children: [
        WinConditionSymbolIcon(symbol: sign.symbol, size: 102 * unit),
        SizedBox(width: 10 * unit),
        Expanded(
          child: SizedBox(
            height: 68 * unit,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: AppText.heading2(sign.text),
            ),
          ),
        ),
      ],
    );
  }

  Widget _tile(BuildContext context, String letter) {
    return Container(
      width: 55 * unit,
      height: 63 * unit,
      margin: EdgeInsets.only(right: 7 * unit),
      decoration: BoxDecoration(
        border: Border.all(
          color: context.appColors.textPrimary,
          width: 7 * unit,
        ),
        borderRadius: BorderRadius.circular(10 * unit),
      ),
      child: FittedBox(child: AppText.heading2(letter)),
    );
  }
}

/// A win condition's symbol in the drawing's line style.
class WinConditionSymbolIcon extends StatelessWidget {
  const WinConditionSymbolIcon({
    super.key,
    required this.symbol,
    required this.size,
  });

  final WinConditionSymbol symbol;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return CustomPaint(
      size: Size.square(size),
      painter: _SymbolPainter(
        symbol: symbol,
        ink: colors.textPrimary,
        accent: colors.primary,
      ),
    );
  }
}

/// Draws in a square of 102 units with the origin in the middle.
class _SymbolPainter extends CustomPainter {
  const _SymbolPainter({
    required this.symbol,
    required this.ink,
    required this.accent,
  });

  final WinConditionSymbol symbol;
  final Color ink;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.width / 102);
    switch (symbol) {
      case WinConditionSymbol.stopwatch:
        _stopwatch(canvas);
      case WinConditionSymbol.hourglass:
        _hourglass(canvas);
      case WinConditionSymbol.bullseye:
        _bullseye(canvas);
      case WinConditionSymbol.heart:
        _heart(canvas);
      case WinConditionSymbol.steps:
        _steps(canvas);
      case WinConditionSymbol.word:
        break;
    }
  }

  void _stroke(Canvas canvas, Path path, [double width = 8]) => canvas.drawPath(
    path,
    Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round,
  );

  void _fill(Canvas canvas, Path path) =>
      canvas.drawPath(path, Paint()..color = accent);

  void _stopwatch(Canvas canvas) {
    const Offset center = Offset(0, 6);
    _fill(
      canvas,
      Path()
        ..moveTo(0, 6)
        ..lineTo(0, -30)
        ..arcToPoint(const Offset(31, 24), radius: const Radius.circular(36))
        ..close(),
    );
    _stroke(
      canvas,
      Path()
        ..addOval(Rect.fromCircle(center: center, radius: 36))
        // Crown and side button.
        ..moveTo(0, -30)
        ..lineTo(0, -44)
        ..moveTo(-12, -46)
        ..lineTo(12, -46)
        ..moveTo(28, -24)
        ..lineTo(35, -31)
        // Hands.
        ..moveTo(0, -16)
        ..lineTo(0, 6)
        ..lineTo(14, 14),
    );
  }

  void _hourglass(Canvas canvas) {
    _fill(
      canvas,
      Path()
        ..moveTo(-17, -18)
        ..lineTo(17, -18)
        ..lineTo(0, 2)
        ..close()
        ..moveTo(-24, 38)
        ..quadraticBezierTo(-20, 20, 0, 18)
        ..quadraticBezierTo(20, 20, 24, 38)
        ..close(),
    );
    final Path glass = Path()
      ..moveTo(-32, -42)
      ..lineTo(32, -42)
      ..moveTo(-32, 42)
      ..lineTo(32, 42);
    for (final double side in const <double>[-1, 1]) {
      glass
        ..moveTo(25 * side, -42)
        ..cubicTo(25 * side, -14, 5 * side, -10, 5 * side, 0)
        ..cubicTo(5 * side, 10, 25 * side, 14, 25 * side, 42);
    }
    _stroke(canvas, glass);
  }

  void _bullseye(Canvas canvas) {
    Path ring(double radius) =>
        Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: radius));
    _stroke(canvas, ring(42));
    _stroke(canvas, ring(25));
    _fill(canvas, ring(10));
    _stroke(canvas, ring(10), 7);
  }

  void _heart(Canvas canvas) {
    final Path heart = Path()
      ..moveTo(0, 34)
      ..cubicTo(-50, 0, -38, -34, -18, -34)
      ..cubicTo(-8, -34, 0, -26, 0, -18)
      ..cubicTo(0, -26, 8, -34, 18, -34)
      ..cubicTo(38, -34, 50, 0, 0, 34)
      ..close();
    _fill(canvas, heart);
    _stroke(canvas, heart);
  }

  void _steps(Canvas canvas) {
    final Path flag = Path()
      ..moveTo(22, -42)
      ..lineTo(-8, -30)
      ..lineTo(22, -18)
      ..close();
    _fill(canvas, flag);
    _stroke(canvas, flag, 7);
    _stroke(
      canvas,
      Path()
        ..moveTo(-44, 42)
        ..lineTo(-18, 42)
        ..lineTo(-18, 24)
        ..lineTo(4, 24)
        ..lineTo(4, 6)
        ..lineTo(44, 6)
        ..moveTo(22, 6)
        ..lineTo(22, -42),
    );
  }

  @override
  bool shouldRepaint(_SymbolPainter old) =>
      old.symbol != symbol || old.ink != ink || old.accent != accent;
}
