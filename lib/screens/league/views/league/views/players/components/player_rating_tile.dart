import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/models/league_player_rating.dart';
import 'package:material_ui/material_ui.dart';

/// Width of the position badge column, shared by the header and the rows so
/// their columns line up.
const double _positionWidth = 32;

/// Width of each number column on the right.
const double _numberWidth = 64;

/// Column labels above the Players list.
class PlayerRatingHeaderRow extends StatelessWidget {
  const PlayerRatingHeaderRow({super.key});

  @override
  Widget build(BuildContext context) {
    final Color muted = context.appColors.textMuted;
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: context.appDimensions.paddingCard.left,
      ),
      child: Row(
        children: [
          const SizedBox(width: _positionWidth),
          const HorizontalGap.small(),
          Expanded(child: AppText.label('Player', color: muted)),
          SizedBox(
            width: _numberWidth,
            child: AppText.label(
              'Rating',
              color: muted,
              textAlign: TextAlign.end,
            ),
          ),
          SizedBox(
            width: _numberWidth,
            child: AppText.label(
              'Matches',
              color: muted,
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }
}

/// One player on the Players tab: position, name, rating and rated matches.
class PlayerRatingTile extends StatelessWidget {
  const PlayerRatingTile({super.key, required this.player});

  final LeaguePlayerRating player;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final dimensions = context.appDimensions;
    final int? position = player.position;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(dimensions.radiusCard),
          border: Border.all(color: colors.surfaceMutedStrong),
        ),
        child: Padding(
          padding: dimensions.paddingCard,
          child: Row(
            children: [
              Container(
                alignment: Alignment.center,
                width: _positionWidth,
                height: 24,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  color: position == null
                      ? colors.surfaceMuted
                      : colors.primary.withValues(alpha: 0.3),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: AppText.bodySmall(
                    position?.toString() ?? '-',
                    fontWeight: FontWeight.bold,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              const HorizontalGap.small(),
              Expanded(
                child: AppText.body(
                  player.displayName,
                  fontWeight: FontWeight.bold,
                  color: colors.textPrimary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              SizedBox(
                width: _numberWidth,
                child: AppText.body(
                  player.rating?.toString() ?? 'Unrated',
                  fontWeight: player.isRated ? FontWeight.bold : null,
                  color: player.isRated ? colors.textPrimary : colors.textMuted,
                  textAlign: TextAlign.end,
                ),
              ),
              SizedBox(
                width: _numberWidth,
                child: AppText.body(
                  player.ratedMatches.toString(),
                  color: colors.textPrimary,
                  textAlign: TextAlign.end,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
