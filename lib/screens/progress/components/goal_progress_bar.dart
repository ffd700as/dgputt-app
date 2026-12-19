import 'package:material_ui/material_ui.dart';

/// Minimum width for value text to appear inside the bar.
const double kMinBarLabelWidth = 55.0;

/// Horizontal offset for text shown outside a short bar.
const double kLabelOffset = 10.0;

/// Padding from right edge to keep the label visible.
const double kRightPadding = 60.0;

/// A reusable progress bar widget for goal stats.
/// Shows a colored animated bar, with the value text either
/// inside the bar or just to the right if the bar is very short.
/// Optionally shows an end label (e.g. "goal" or "record") at the far right.
class GoalProgressBar extends StatelessWidget {
  final double percent;
  final double containerWidth;
  final String valueText;
  final Color barColor;
  final TextStyle textStyle;
  final Widget? endLabel;
  final Duration duration;

  const GoalProgressBar({
    required this.percent,
    required this.containerWidth,
    required this.valueText,
    required this.barColor,
    required this.textStyle,
    this.endLabel,
    this.duration = const Duration(milliseconds: 400),
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    // Clamp percent between 0 and 1
    final double safePercent = percent.clamp(0.0, 1.0);
    final double barWidth = containerWidth * safePercent;

    return Semantics(
      label: 'Progress: $valueText',
      value: valueText,
      child: Stack(
        children: [
          AnimatedContainer(
            duration: duration,
            width: barWidth,
            height: double.infinity,
            decoration: BoxDecoration(
              color: barColor,
              borderRadius: BorderRadius.circular(8),
            ),
            child: (barWidth >= kMinBarLabelWidth && barWidth > 0)
                ? Center(child: Text(valueText, style: textStyle))
                : null,
          ),
          if (barWidth < kMinBarLabelWidth && barWidth > 0)
            Positioned(
              left: barWidth + kLabelOffset > containerWidth - kRightPadding
                  ? containerWidth - kRightPadding
                  : barWidth + kLabelOffset,
              top: 0,
              bottom: 0,
              child: Center(child: Text(valueText, style: textStyle)),
            ),
          if (barWidth == 0)
            Positioned(
              left: kLabelOffset,
              top: 0,
              bottom: 0,
              child: Center(child: Text(valueText, style: textStyle)),
            ),
          if (endLabel != null)
            Positioned(right: 8.0, top: 0, bottom: 0, child: endLabel!),
        ],
      ),
    );
  }
}
