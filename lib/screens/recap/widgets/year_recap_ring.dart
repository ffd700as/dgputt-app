import 'dart:math' as math;

import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/models/year_recap.dart';
import 'package:dgputt/utils/recap_format.dart';
import 'package:material_ui/material_ui.dart';

/// The year as a ring around [child]: a line for each day, clockwise from 1
/// January, standing out where there were putts.
class YearRecapRing extends StatelessWidget {
  const YearRecapRing({
    super.key,
    required this.year,
    required this.start,
    required this.child,
  });

  final YearRecap year;

  /// First day of the year.
  final DateTime start;

  /// Scaled down to fit inside the ring.
  final Widget child;

  static const double _maxSize = 340;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _maxSize),
        child: AspectRatio(
          aspectRatio: 1,
          child: CustomPaint(
            painter: _RingPainter(
              year: year,
              start: start,
              putted: colors.textPrimary,
              empty: colors.textPrimary.withValues(alpha: 0.18),
              biggest: context.gameColors.twenty,
              letterStyle: context.appText.label.copyWith(
                color: colors.textPrimary,
              ),
            ),
            child: Center(
              child: FractionallySizedBox(
                widthFactor: 0.58,
                heightFactor: 0.52,
                child: FittedBox(fit: BoxFit.scaleDown, child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.year,
    required this.start,
    required this.putted,
    required this.empty,
    required this.biggest,
    required this.letterStyle,
  });

  final YearRecap year;
  final DateTime start;
  final Color putted;
  final Color empty;
  final Color biggest;
  final TextStyle letterStyle;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final days = DateTime.utc(start.year + 1)
        .difference(DateTime.utc(start.year))
        .inDays;
    final biggestDay = year.biggestDay?.key;

    Offset at(double day, double distance) {
      final angle = day / days * 2 * math.pi - math.pi / 2;
      return center +
          Offset(math.cos(angle), math.sin(angle)) * radius * distance;
    }

    for (var i = 0; i < days; i++) {
      final day = DateTime(start.year, 1, i + 1);
      final hasPutts = year.dayPutts.containsKey(day);
      final isBiggest = day == biggestDay;
      canvas.drawLine(
        at(i + 0.5, 0.84),
        at(i + 0.5, hasPutts ? 1 : 0.9),
        Paint()
          ..strokeWidth = isBiggest ? 4 : 1.8
          ..color = isBiggest
              ? biggest
              : hasPutts
              ? putted
              : empty,
      );
    }

    for (var month = 1; month <= 12; month++) {
      final middle = DateTime.utc(
        start.year,
        month,
        15,
      ).difference(DateTime.utc(start.year)).inDays;
      final letter = TextPainter(
        text: TextSpan(text: recapMonthName(month)[0], style: letterStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      letter.paint(
        canvas,
        at(middle + 0.5, 0.75) - letter.size.center(Offset.zero),
      );
      letter.dispose();
    }
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      year != oldDelegate.year || putted != oldDelegate.putted;
}
