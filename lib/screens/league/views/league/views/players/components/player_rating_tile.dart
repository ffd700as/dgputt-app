import 'package:dgputt/components/pdga_number_link.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/models/league_player_rating.dart';
import 'package:material_ui/material_ui.dart';

/// Width of the rating column, shared by the header and the rows so the PDGA
/// numbers line up beside it. It grows with the user's text size.
const double _ratingWidth = 76;

TextScaler _textScaler(BuildContext context) =>
    MediaQuery.textScalerOf(context)
        .clamp(minScaleFactor: 1, maxScaleFactor: 1.3);

/// Column labels above the Players list.
class PlayerRatingHeaderRow extends StatelessWidget {
  const PlayerRatingHeaderRow({super.key});

  @override
  Widget build(BuildContext context) {
    final Color muted = context.appColors.textMuted;
    final TextScaler scaler = _textScaler(context);
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: context.appDimensions.paddingCard.left,
      ),
      child: Row(
        children: [
          Expanded(child: AppText.label('Player', color: muted)),
          AppText.label('PDGA', color: muted),
          SizedBox(
            width: scaler.scale(_ratingWidth),
            child: AppText.label(
              'Rating',
              color: muted,
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }
}

/// One player on the Players tab: name, PDGA number, and the
/// rating above the number of rated matches.
class PlayerRatingTile extends StatelessWidget {
  const PlayerRatingTile({super.key, required this.player});

  final LeaguePlayerRating player;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final dimensions = context.appDimensions;
    final TextScaler scaler = _textScaler(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(dimensions.radiusCard),
          border: Border.all(color: colors.surfaceMutedStrong),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: dimensions.paddingCard.left,
            vertical: dimensions.paddingCard.top / 2,
          ),
          child: Row(
            children: [
              Expanded(
                child: AppText.body(
                  player.displayName,
                  fontWeight: FontWeight.bold,
                  color: colors.textPrimary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const HorizontalGap.small(),
              if (player.pdgaNumber.isNotEmpty)
                PdgaNumberLink(pdgaNumber: player.pdgaNumber),
              SizedBox(
                width: scaler.scale(_ratingWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    AppText.bodySmall(
                      player.rating?.toString() ?? 'Unrated',
                      fontWeight: player.isRated ? FontWeight.bold : null,
                      color: player.isRated
                          ? colors.textPrimary
                          : colors.textMuted,
                    ),
                    // Smaller than AppText.label, the smallest text style, but
                    // scaled with the user's text size in the same way.
                    Text(
                      player.ratedMatches == 1
                          ? '1 match'
                          : '${player.ratedMatches} matches',
                      style: context.appText.label.copyWith(
                        fontSize: 10,
                        color: colors.textMuted,
                      ),
                      textScaler: scaler,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
