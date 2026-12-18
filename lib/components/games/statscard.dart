import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';

/// A reusable card widget to display a statistic (e.g., average or personal best).
class StatsCard extends StatelessWidget {
  /// Label to display below the value (e.g., 'Avg', 'PB').
  final String label;

  /// The value to display (e.g., '7.5 m', '12 ft').
  final String value;

  /// The primary color for the card background tint.
  final Color color;

  final IconData? icon;
  final Color? iconColor;
  final double? width;
  final bool iconInLabel;

  const StatsCard({
    super.key,
    required this.label,
    required this.value,
    required this.color,
    this.icon,
    this.iconColor,
    this.width,
    this.iconInLabel = false,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: Colors.transparent,
      child: Container(
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        width: width ?? double.infinity,
        padding: const EdgeInsets.all(12.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Long values (ranges, big numbers) shrink rather than clip
                // when the card is narrow or the text scale is turned up.
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: AppText.heading2(value),
                  ),
                ),
                if (icon != null && !iconInLabel) ...[
                  const HorizontalGap.tiny(),
                  Icon(icon, size: 24, color: iconColor),
                ],
              ],
            ),
            const VerticalGap.tiny(),
            if (iconInLabel && icon != null)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 16, color: iconColor),
                  const HorizontalGap.tiny(),
                  AppText.bodySmall(label),
                ],
              )
            else
              AppText.bodySmall(label),
          ],
        ),
      ),
    );
  }
}
