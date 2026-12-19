import 'package:dgputt/models/round/basket_point.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:material_ui/material_ui.dart';

class BasketGrid extends StatelessWidget {
  final Color? color;
  final int cols;
  final int rows;
  const BasketGrid({super.key, this.color, int? cols, int? rows})
    : cols = cols ?? BasketX.values.length,
      rows = rows ?? BasketY.values.length;

  @override
  Widget build(BuildContext context) {
    final gridColor = color ?? context.appColors.textMuted;
    return CustomPaint(
      size: Size.infinite,
      painter: _BasketGridPainter(gridColor, cols, rows),
    );
  }
}

class _BasketGridPainter extends CustomPainter {
  final Color color;
  final int cols;
  final int rows;
  _BasketGridPainter(this.color, this.cols, this.rows);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (int i = 1; i < cols; i++) {
      final x = size.width * i / cols;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (int j = 1; j < rows; j++) {
      final y = size.height * j / rows;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
