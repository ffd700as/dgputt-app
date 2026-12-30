import 'package:dgputt/components/games/game_data_cards.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/utils/own_game_stats.dart';
import 'package:material_ui/material_ui.dart';

/// The player's average to the left of [child] and personal best to the
/// right, in the cards of the standard games.
///
/// Both count what the game is decided on: points, stations, time or putts.
/// The percentage is putts made.
class OwnGameCards extends StatelessWidget {
  const OwnGameCards({super.key, required this.stats, required this.child});

  /// The player's earlier rounds, or null until they are loaded.
  final OwnGameStats? stats;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Row(
      children: [
        GameDataCard(
          flex: 1,
          color: colors.info,
          text: stats?.averageText ?? '-',
          subtitle: 'avg',
          percent: stats?.averagePercent ?? 0,
          percentDecimals: 0,
          animationDuration: 500,
        ),
        Expanded(flex: 2, child: child),
        GameDataCard(
          flex: 1,
          color: colors.warning,
          text: stats?.bestText ?? '-',
          subtitle: 'pb',
          percent: stats?.bestPercent ?? 0,
          percentDecimals: 0,
          animationDuration: 600,
        ),
      ],
    );
  }
}
