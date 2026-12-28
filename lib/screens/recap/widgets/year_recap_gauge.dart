import 'dart:math' as math;

import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:material_ui/material_ui.dart';

/// A number inside a ring that is filled as far as [share] goes, with what it
/// is and how it changed below. Stands on the page itself, without a panel.
class YearRecapGauge extends StatelessWidget {
  const YearRecapGauge({
    super.key,
    required this.value,
    required this.label,
    required this.share,
    required this.color,
    this.change,
  });

  final String value;
  final String label;

  /// 0-1.
  final double share;
  final Color color;
  final Widget? change;

  static const double _size = 112;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      SizedBox.square(
        dimension: _size,
        child: CustomPaint(
          painter: _GaugePainter(
            share: share.clamp(0, 1),
            color: color,
            track: context.appColors.textPrimary.withValues(alpha: 0.1),
          ),
          child: Center(
            child: FractionallySizedBox(
              widthFactor: 0.66,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: AppText.heading1(value, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ),
      ),
      const VerticalGap.small(),
      AppText.body(label, textAlign: TextAlign.center),
      if (change != null) FittedBox(fit: BoxFit.scaleDown, child: change),
    ],
  );
}

class _GaugePainter extends CustomPainter {
  _GaugePainter({
    required this.share,
    required this.color,
    required this.track,
  });

  final double share;
  final Color color;
  final Color track;

  static const double _width = 10;

  @override
  void paint(Canvas canvas, Size size) {
    final ring = (Offset.zero & size).deflate(_width / 2);
    Paint stroke(Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _width
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawOval(ring, stroke(track));
    if (share > 0) {
      canvas.drawArc(
        ring,
        -math.pi / 2,
        share * 2 * math.pi,
        false,
        stroke(color),
      );
    }
  }

  @override
  bool shouldRepaint(_GaugePainter oldDelegate) =>
      share != oldDelegate.share ||
      color != oldDelegate.color ||
      track != oldDelegate.track;
}
