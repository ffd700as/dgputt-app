import 'package:dgputt/components/progress/badge_disc.dart';
import 'package:dgputt/components/progress/badge_visuals.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/services/data/badge_service.dart';
import 'package:material_ui/material_ui.dart';

/// A badge told in full: the disc, what it is, the level it stands at, and how
/// far through that level the player is.
///
/// The one layout for this, drawn once and used twice - in the detail dialog
/// and, scaled up, on the share card. Sharing the widget rather than the design
/// is what keeps the exported image the same object the player tapped, down to
/// the proportions: the card scales this whole block by a single factor, so
/// nothing inside it can drift out of step.
///
/// Chrome belongs to the surface, not here: no close button, no share button,
/// no card background. Those mean something in a dialog and nothing in an
/// image.
class BadgeCard extends StatelessWidget {
  const BadgeCard({super.key, required this.badge, this.discSize = 132});

  final PlayerBadge badge;

  /// Diameter of the disc. Everything else is type, and follows the text
  /// scale, so this is the only size worth stating.
  final double discSize;

  /// Width this block is authored against. The share card lays it out at this
  /// width and scales the result, which is what makes the two identical.
  static const double designWidth = 320;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final progress = badge.progress;
    final mastered = progress.mastered;
    final accent = mastered
        ? BadgeDisc.masteredRingColor
        : badge.color(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: BadgeDisc(
            color: badge.color(context),
            icon: badge.icon,
            iconAsset: badge.iconAsset,
            progress: progress,
            size: discSize,
          ),
        ),
        const VerticalGap.medium(),
        // Colours are read from the theme on every line, never left to the
        // text style's own: the share card locks the palette but not the text
        // theme, so a line that skipped this would export in the viewer's
        // colours.
        AppText.heading2(
          badge.label,
          textAlign: TextAlign.center,
          color: colors.textPrimary,
        ),
        const VerticalGap.tiny(),
        if (mastered)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.workspace_premium_rounded,
                size: 18,
                color: BadgeDisc.masteredRingColor,
              ),
              const HorizontalGap.small(),
              AppText.body(
                badge.levelLabel,
                fontWeight: FontWeight.w600,
                color: colors.textPrimary,
              ),
            ],
          )
        else
          AppText.body(
            badge.levelLabel,
            textAlign: TextAlign.center,
            color: colors.textMuted,
          ),
        const VerticalGap.medium(),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: progress.progress,
            minHeight: 8,
            backgroundColor: colors.surface,
            valueColor: AlwaysStoppedAnimation<Color>(accent),
          ),
        ),
        const VerticalGap.small(),
        AppText.bodySmall(
          badge.nextLabel,
          textAlign: TextAlign.center,
          color: colors.textMuted,
        ),
        const VerticalGap.large(),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _Stat(
              value: formatBadgeCount(progress.value),
              label: badge.unit.plural,
            ),
            _Stat(
              value: '${progress.level}',
              label: 'level',
              suffix: ' / ${progress.maxLevel}',
            ),
          ],
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, this.suffix});

  final String value;
  final String label;

  /// Quieter tail on the figure - the ladder's length, which matters for
  /// reading the number but should not compete with it.
  final String? suffix;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          mainAxisSize: MainAxisSize.min,
          children: [
            AppText.heading2(value, color: colors.textPrimary),
            if (suffix != null)
              AppText.bodySmall(suffix!, color: colors.textMuted),
          ],
        ),
        AppText.label(
          label.toUpperCase(),
          color: colors.textMuted,
          fontWeight: FontWeight.bold,
        ),
      ],
    );
  }
}
