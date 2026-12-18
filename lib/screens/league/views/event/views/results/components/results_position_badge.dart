import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:material_ui/material_ui.dart';

/// The pill holding a row's place in the table.
///
/// Every format's table opens with this, so a player reads their position the
/// same way whichever event they are looking at.
class ResultsPositionBadge extends StatelessWidget {
  const ResultsPositionBadge({
    super.key,
    required this.position,
    this.compact = false,
    this.textColor,
  });

  /// The place, or null for a row that has none yet.
  final int? position;

  final bool compact;

  /// Overrides the number's colour, for podium places.
  final Color? textColor;

  @override
  Widget build(BuildContext context) {
    final String label = position == null ? '-' : '$position';
    final double height = compact ? 16 : 20;
    final double minWidth = (label.length > 2)
        ? (compact ? 28 : 36)
        : (label.length > 1)
        ? (compact ? 22 : 28)
        : height;
    return Container(
      height: height,
      constraints: BoxConstraints(minWidth: minWidth),
      alignment: Alignment.center,
      // A one-digit badge plus this margin is the header's '#' column; wider
      // places push the name along rather than crowding it.
      margin: EdgeInsets.only(right: compact ? 6 : 8),
      decoration: BoxDecoration(
        color: compact
            ? context.appColors.surfaceMutedStrong
            : context.appColors.secondary.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(50),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: compact ? 2 : 4),
        child: AppText.bodySmall(
          label,
          fontWeight: FontWeight.bold,
          color: textColor ?? (compact ? context.appColors.textMuted : null),
        ),
      ),
    );
  }
}
