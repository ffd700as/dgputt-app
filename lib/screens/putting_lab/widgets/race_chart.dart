import 'dart:math' as math;

import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/models/experiment.dart';
import 'package:dgputt/screens/putting_lab/widgets/lab_option.dart';
import 'package:dgputt/screens/putting_lab/widgets/lab_widgets.dart';
import 'package:dgputt/services/putting_lab/experiment_result.dart';
import 'package:material_ui/material_ui.dart';

/// The hit rates of the options as the putts came in. With two there is a
/// shaded band where the true rate probably is; it narrows with every putt.
class RaceChart extends StatelessWidget {
  const RaceChart({
    super.key,
    required this.race,
    required this.names,
    required this.shown,
  });

  final List<LabResult> race;
  final List<String> names;

  /// 0 to 1, how much of the race has been run. For the replay.
  final Animation<double> shown;

  @override
  Widget build(BuildContext context) {
    final TextStyle text = context.appText.label.copyWith(
      color: context.appColors.textPrimary,
    );
    return Semantics(
      image: true,
      label:
          'Hit rate from the first putts to the last. Now '
          '${[for (int i = 0; i < names.length; i++) '${names[i]} ${labPercent(race.last.rate(i))}'].join(', ')}.',
      child: CustomPaint(
        size: const Size(double.infinity, 160),
        painter: _RacePainter(
          race: race,
          shown: shown,
          colors: [
            for (int i = 0; i < names.length; i++) labOptionColor(context, i),
          ],
          onColors: [
            for (int i = 0; i < names.length; i++) onLabOptionColor(context, i),
          ],
          grid: context.appColors.textPrimary.withValues(alpha: 0.12),
          text: text,
        ),
      ),
    );
  }
}

class _RacePainter extends CustomPainter {
  _RacePainter({
    required this.race,
    required this.shown,
    required this.colors,
    required this.onColors,
    required this.grid,
    required this.text,
  }) : super(repaint: shown);

  final List<LabResult> race;
  final Animation<double> shown;
  final List<Color> colors;
  final List<Color> onColors;
  final Color grid;
  final TextStyle text;

  static const double _dot = 8;

  @override
  void paint(Canvas canvas, Size size) {
    final TextPainter top = _label('100%');
    final double left = top.width + 8;
    final double bottom = size.height - top.height - 6;
    final double right = size.width - _dot;
    const double ceiling = _dot;

    // From the quarter below the lowest line, so the race fills the chart.
    double lowest = 1;
    for (final LabResult r in race) {
      for (int o = 0; o < r.options; o++) {
        lowest = math.min(lowest, r.rate(o));
      }
    }
    final double floor = math
        .min(0.75, (lowest * 4 - 0.001).floor() / 4)
        .clamp(0, 0.75)
        .toDouble();
    final double first = race.first.totalPutts.toDouble();
    final double span = math.max(1, race.last.totalPutts - first);

    double x(LabResult r) =>
        left + (right - left) * (r.totalPutts - first) / span;
    double y(double rate) =>
        bottom -
        (bottom - ceiling) * (rate.clamp(floor, 1) - floor) / (1 - floor);

    final Paint line = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (double g = floor; g <= 1; g += 0.25) {
      canvas.drawLine(Offset(left, y(g)), Offset(right, y(g)), line);
      final TextPainter label = _label(labPercent(g));
      label.paint(canvas, Offset(0, y(g) - label.height / 2));
    }
    _label(labCount(race.first.totalPutts, 'putt'))
        .paint(canvas, Offset(left, bottom + 6));
    final TextPainter end = _label('${race.last.totalPutts}');
    end.paint(canvas, Offset(size.width - end.width, bottom + 6));

    // Between two points the race stands on the line from one to the other.
    final double at = shown.value * (race.length - 1);
    final int whole = at.floor();
    List<Offset> track(double Function(LabResult) of) => [
      for (int i = 0; i <= whole; i++) Offset(x(race[i]), y(of(race[i]))),
      if (whole < race.length - 1)
        Offset.lerp(
          Offset(x(race[whole]), y(of(race[whole]))),
          Offset(x(race[whole + 1]), y(of(race[whole + 1]))),
          at - whole,
        )!,
    ];

    final int options = race.first.options;
    for (int o = 0; options == 2 && o < 2; o++) {
      canvas.drawPath(
        Path()..addPolygon([
          ...track((LabResult r) => r.rate(o) + 1.96 * r.errorOf(o)),
          ...track((LabResult r) => r.rate(o) - 1.96 * r.errorOf(o)).reversed,
        ], true),
        Paint()..color = colors[o].withValues(alpha: 0.16),
      );
    }
    // The best last, on top of the others.
    for (final int o in race.last.ranking.reversed) {
      final List<Offset> points = track((LabResult r) => r.rate(o));
      canvas.drawPath(
        Path()..addPolygon(points, false),
        Paint()
          ..color = colors[o]
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(points.last, _dot, Paint()..color = colors[o]);
      final TextPainter letter = TextPainter(
        text: TextSpan(
          text: labLetters[o],
          style: text.copyWith(
            color: onColors[o],
            fontSize: 11,
            height: 1,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      letter.paint(
        canvas,
        points.last - Offset(letter.width / 2, letter.height / 2),
      );
    }
  }

  TextPainter _label(String value) => TextPainter(
    text: TextSpan(text: value, style: text),
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  bool shouldRepaint(_RacePainter old) =>
      old.race != race || old.colors[0] != colors[0] || old.text != text;
}
