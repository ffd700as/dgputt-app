import 'package:dgputt/components/progress/badge_detail_dialog.dart';
import 'package:dgputt/components/progress/badge_disc.dart';
import 'package:dgputt/components/progress/badge_visuals.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/services/data/badge_service.dart';
import 'package:material_ui/material_ui.dart';

/// Badges laid out three to a row.
///
/// A [Wrap] rather than a `GridView`: a grid wants a fixed cell aspect, and the
/// tile's height is not fixed - it follows the reader's text scale, and a
/// larger scale would push the level line out of a cell sized for the default.
/// Here each row takes the height its own tiles need.
class BadgeGrid extends StatelessWidget {
  const BadgeGrid({
    super.key,
    required this.badges,
    this.flag,
    this.columns = 3,
  });

  final List<PlayerBadge> badges;

  /// Country flag for a badge shared from the detail dialog.
  final String? flag;
  final int columns;

  @override
  Widget build(BuildContext context) {
    final spacing = context.appSpacing.verticalMd;
    final runSpacing = context.appSpacing.verticalLg;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: runSpacing,
          children: [
            for (final badge in badges)
              SizedBox(
                width: width,
                child: BadgeTile(badge: badge),
              ),
          ],
        );
      },
    );
  }
}

/// One badge in the grid: the disc, the game it belongs to, and the level it
/// stands at. Tapping it opens [BadgeDetailDialog].
class BadgeTile extends StatelessWidget {
  const BadgeTile({super.key, required this.badge, this.flag, this.size = 84});

  final PlayerBadge badge;

  /// Country flag, passed on to the card a shared badge is drawn as.
  final String? flag;

  /// Diameter of the disc; the labels sit under it.
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return InkWell(
      onTap: () => BadgeDetailDialog.show(context, badge, flag: flag),
      borderRadius: BorderRadius.circular(size),
      child: Semantics(
        button: true,
        label: '${badge.label}, ${badge.levelLabel}',
        excludeSemantics: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            BadgeDisc(
              color: badge.color(context),
              icon: badge.icon,
              iconAsset: badge.iconAsset,
              progress: badge.progress,
              size: size,
            ),
            const VerticalGap.small(),
            AppText.bodySmall(
              badge.label,
              textAlign: TextAlign.center,
              fontWeight: FontWeight.w600,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            // The mastered caption steps up out of grey - it is the only level
            // worth reading twice.
            AppText.label(
              badge.levelLabel,
              textAlign: TextAlign.center,
              color: badge.progress.mastered
                  ? colors.textPrimary
                  : colors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}
