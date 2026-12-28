import 'package:dgputt/components/games/game_data_cards.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/utils/custom_game_session.dart';
import 'package:dgputt/utils/own_game_stats.dart';
import 'package:material_ui/material_ui.dart';

/// Average, this round and personal best, as on the standard games.
///
/// All three count what the game is decided on: points, stations, time or
/// putts. The percentage under each is putts made.
class OwnGameCards extends StatelessWidget {
  const OwnGameCards({super.key, required this.session, required this.stats});

  final CustomGameSession session;

  /// The player's earlier rounds, or null until they are loaded.
  final OwnGameStats? stats;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final end = session.config.roundEnd;
    return Row(
      children: [
        GameDataCard(
          flex: 1,
          color: colors.info,
          text: stats?.averageText ?? '-',
          subtitle: 'avg',
          percent: stats?.averagePercent ?? 0,
          animationDuration: 500,
        ),
        GameDataCard(
          flex: 1,
          color: colors.success,
          text: end == RoundEnd.time
              ? LeagueEventProvider.formatTime(session.resultMs)
              : null,
          data:
              '${switch (end) {
                RoundEnd.allStations => session.points,
                RoundEnd.targetScore || RoundEnd.survival => session.played,
                RoundEnd.time => 0,
                RoundEnd.gauntlet => session.taken,
              }}',
          subtitle: OwnGameStats.unitOf(end),
          percent: session.taken == 0 ? 0 : session.made / session.taken * 100,
          animationDuration: 800,
        ),
        GameDataCard(
          flex: 1,
          color: colors.warning,
          text: stats?.bestText ?? '-',
          subtitle: 'pb',
          percent: stats?.bestPercent ?? 0,
          animationDuration: 600,
        ),
      ],
    );
  }
}
