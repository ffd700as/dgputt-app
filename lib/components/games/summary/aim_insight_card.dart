import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/services/data/aim_insight_service.dart';
import 'package:material_ui/material_ui.dart';

/// The single loudest thing an aim round's hit pattern says, as one card:
/// a bold claim, a sentence of what it means, and a pointer to the full hit
/// map in Progress.
///
/// One claim on purpose. The finish panel already carries every number; this
/// card's job is the reading - where the group sits, which way it stretches,
/// or how tight it is against the player's norm - not another row of stats.
class AimInsightCard extends StatelessWidget {
  const AimInsightCard({super.key, required this.insight});

  final AimInsight insight;

  /// Precision shifts borrow the range-verdict colour language - blue for
  /// beating your own norm, orange for falling short. Pattern reads (bias,
  /// spread shape) are neutral information, so they take the game colour.
  Color _color(BuildContext context) {
    final colors = context.appColors;
    switch (insight.type) {
      case AimInsightType.precisionUp:
        return colors.secondary;
      case AimInsightType.precisionDown:
        return colors.warning;
      case AimInsightType.balanced:
        return colors.success;
      case AimInsightType.tooFewShots:
        return colors.textMuted;
      case AimInsightType.biasLeft:
      case AimInsightType.biasRight:
      case AimInsightType.biasHigh:
      case AimInsightType.biasLow:
      case AimInsightType.spreadHorizontal:
      case AimInsightType.spreadVertical:
        return context.gameColors.aim;
    }
  }

  IconData get _icon {
    switch (insight.type) {
      case AimInsightType.biasLeft:
        return Icons.arrow_back;
      case AimInsightType.biasRight:
        return Icons.arrow_forward;
      case AimInsightType.biasHigh:
        return Icons.arrow_upward;
      case AimInsightType.biasLow:
        return Icons.arrow_downward;
      case AimInsightType.spreadHorizontal:
        return Icons.swap_horiz;
      case AimInsightType.spreadVertical:
        return Icons.swap_vert;
      case AimInsightType.precisionUp:
        return Icons.trending_up;
      case AimInsightType.precisionDown:
        return Icons.trending_down;
      case AimInsightType.balanced:
        return Icons.check_circle_outline;
      case AimInsightType.tooFewShots:
        return Icons.help_outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _color(context);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(_icon, size: 16, color: color),
              const HorizontalGap.tiny(),
              Flexible(
                child: AppText.bodySmall(
                  insight.headline.toUpperCase(),
                  context: context,
                  color: color,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const VerticalGap.tiny(),
          AppText.bodySmall(insight.detail, context: context),
        ],
      ),
    );
  }
}
