import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/league_season_recap.dart';
import 'package:dgputt/screens/league/views/event/components/share/league_event_share.dart'
    show placeLabel;
import 'package:dgputt/screens/recap/widgets/year_recap_parts.dart';
import 'package:dgputt/utils/recap_format.dart';
import 'package:material_ui/material_ui.dart';

/// The league seasons the player finished in the year: where they ended up,
/// and how often they were there. One gets the page to itself, more get a
/// panel each.
class YearRecapLeaguePage extends StatelessWidget {
  const YearRecapLeaguePage({super.key, required this.seasons});

  /// Never empty.
  final List<LeagueSeasonRecap> seasons;

  @override
  Widget build(BuildContext context) => seasons.length == 1
      ? _single(context, seasons.single)
      : YearRecapPage(
          title: 'Your league seasons',
          children: [for (final season in seasons) _panel(context, season)],
        );

  Widget _single(BuildContext context, LeagueSeasonRecap season) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      AppText.heading1('Your league season', textAlign: TextAlign.center),
      const VerticalGap.small(),
      AppText.body(season.league, textAlign: TextAlign.center),
      AppText.bodySmall(season.season, textAlign: TextAlign.center),
      const VerticalGap.xLarge(),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          placeLabel(season.place),
          style: context.appText.heading1.copyWith(
            fontSize: 80,
            fontWeight: FontWeight.w700,
            height: 1,
          ),
        ),
      ),
      const VerticalGap.small(),
      AppText.body(_players(season)),
      const VerticalGap.xLarge(),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (season.wins > 0)
            Expanded(
              child: _number(
                context,
                '${season.wins}',
                _wins(season),
                isWin: true,
              ),
            ),
          Expanded(
            child: _number(
              context,
              recapNumber(season.points),
              season.points == 1 ? 'point' : 'points',
            ),
          ),
        ],
      ),
      const VerticalGap.xLarge(),
      _Attendance(events: season.events, dotSize: 18, isCentered: true),
      const VerticalGap.medium(),
      AppText.body(_attended(season), fontWeight: FontWeight.bold),
    ],
  );

  Widget _panel(BuildContext context, LeagueSeasonRecap season) =>
      YearRecapPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppText.body(season.league, fontWeight: FontWeight.bold),
            AppText.bodySmall(season.season),
            const VerticalGap.small(),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                AppText.heading1(
                  placeLabel(season.place),
                  fontWeight: FontWeight.bold,
                ),
                AppText.bodySmall(
                  [
                    _players(season),
                    if (season.wins > 0) '${season.wins} ${_wins(season)}',
                  ].join(' · '),
                ),
              ],
            ),
            const VerticalGap.small(),
            _Attendance(events: season.events, dotSize: 12),
            const VerticalGap.small(),
            AppText.bodySmall(_attended(season)),
          ],
        ),
      );

  /// With the color of a win in the dots below when [isWin].
  Widget _number(
    BuildContext context,
    String value,
    String label, {
    bool isWin = false,
  }) => Column(
    children: [
      AppText.heading2(value, fontWeight: FontWeight.bold),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (isWin) ...[
            const _Dot(result: SeasonEventResult.won, size: 10),
            const HorizontalGap.tiny(),
          ],
          Flexible(child: AppText.bodySmall(label)),
        ],
      ),
    ],
  );

  String _players(LeagueSeasonRecap season) =>
      'of ${season.players} ${season.players == 1 ? 'player' : 'players'}';

  String _wins(LeagueSeasonRecap season) =>
      season.wins == 1 ? 'event win' : 'event wins';

  String _attended(LeagueSeasonRecap season) =>
      '${season.attended} of ${season.events.length} '
      '${season.events.length == 1 ? 'event' : 'events'}';
}

/// A dot for each event of the season. The count is written out under it.
class _Attendance extends StatelessWidget {
  const _Attendance({
    required this.events,
    required this.dotSize,
    this.isCentered = false,
  });

  final List<SeasonEventResult> events;
  final double dotSize;
  final bool isCentered;

  static const int _perRow = 10;

  @override
  Widget build(BuildContext context) {
    final gap = dotSize / 3;
    return ExcludeSemantics(
      child: ConstrainedBox(
        // Ten to a row on the single page, so they can be counted.
        constraints: BoxConstraints(
          maxWidth: isCentered
              ? _perRow * dotSize + (_perRow - 1) * gap + 0.5
              : double.infinity,
        ),
        child: Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final event in events) _Dot(result: event, size: dotSize),
          ],
        ),
      ),
    );
  }
}

/// Filled when the player was there, yellow when they won.
class _Dot extends StatelessWidget {
  const _Dot({required this.result, required this.size});

  final SeasonEventResult result;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: switch (result) {
          SeasonEventResult.missed => null,
          SeasonEventResult.played => context.gameColors.sevens,
          SeasonEventResult.won => colors.primary,
        },
        border: result == SeasonEventResult.missed
            ? Border.all(
                color: colors.textPrimary.withValues(alpha: 0.35),
                width: 1.5,
              )
            : null,
      ),
    );
  }
}
