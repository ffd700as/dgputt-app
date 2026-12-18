import 'package:dgputt/components/games/share/badge_share_card.dart';
import 'package:dgputt/components/games/share/share_sheet.dart';
import 'package:dgputt/components/progress/badge_card.dart';
import 'package:dgputt/components/progress/badge_disc.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/services/data/badge_service.dart';
import 'package:material_ui/material_ui.dart';

/// What one badge is worth, on tapping it: how far into the level it is, how
/// much has been counted, and which level that makes.
///
/// Deliberately small - it answers the question the grid raises ("how close am
/// I?") and nothing else. The mastered badge is the exception: there is no next
/// level to progress towards, so the bar gives way to the achievement itself.
class BadgeDetailDialog extends StatelessWidget {
  const BadgeDetailDialog({super.key, required this.badge, this.flag});

  final PlayerBadge badge;

  /// Country flag worn by the card this badge is shared as.
  final String? flag;

  static Future<void> show(
    BuildContext context,
    PlayerBadge badge, {
    String? flag,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => BadgeDetailDialog(badge: badge, flag: flag),
    );
  }

  /// Hand the badge to the standard share flow, drawn as the standard card on
  /// the standard background - the same screen every other share opens.
  Future<void> _share(BuildContext context) {
    return ShareSheet.forCard(
      context,
      card: BadgeShareCard(badge: badge, date: DateTime.now(), flag: flag),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final dimensions = context.appDimensions;
    final mastered = badge.progress.mastered;

    return Dialog(
      backgroundColor: colors.background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(dimensions.radiusCard),
        // The final level rings the dialog the same way it rings the disc.
        side: mastered
            ? const BorderSide(color: BadgeDisc.masteredRingColor, width: 2)
            : BorderSide.none,
      ),
      child: Padding(
        padding: dimensions.paddingCard,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Nothing to post below level 1: the badge has not been earned
                // yet, and a grey outline is not an achievement. The button is
                // absent rather than disabled - a dead control invites a tap
                // and explains nothing.
                if (badge.progress.earned)
                  IconButton(
                    tooltip: 'Share',
                    onPressed: () => _share(context),
                    icon: Icon(Icons.ios_share, color: colors.secondary),
                  )
                else
                  const SizedBox.shrink(),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            BadgeCard(badge: badge),
            const VerticalGap.small(),
          ],
        ),
      ),
    );
  }
}
