import 'package:dgputt/screens/league/views/league/views/leaderboard/components/player_tile/rounds_row.dart';
import 'package:dgputt/screens/league/views/league/views/leaderboard/components/player_tile/worst_best_row.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class PlayerTile extends StatelessWidget {
  final Map<String, dynamic> player;
  const PlayerTile({super.key, required this.player});

  @override
  Widget build(BuildContext context) {
    final String rankText = player['pos'].toString();
    final bool isTripleDigit = rankText.length >= 3;
    final double badgeWidth = isTripleDigit ? 32 : 20;
    return Padding(
      padding: const EdgeInsets.all(2.0),
      child: Card(
        elevation: 0.5,
        margin: const EdgeInsets.all(0),
        child: ExpansionTile(
          leading: Container(
            alignment: Alignment.center,
            height: 20,
            width: badgeWidth,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              color: context.appColors.primary.withValues(alpha: 0.3),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: AppText.bodySmall(rankText, fontWeight: FontWeight.bold),
            ),
          ),
          title: AppText.bodySmall(
            player['player'],
            fontWeight: FontWeight.bold,
          ),
          trailing: SizedBox(
            width: 150,
            child: Row(
              children: [
                SizedBox(
                  width: 50,
                  child: AppText.bodySmall(
                    ((player['roundsData'] as List?)?.length ?? 0) <
                            ((player['validRounds'] as int?) ?? 0)
                        ? '${player['bestRounds']}*'
                        : player['bestRounds'].toString(),
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Container(
                  alignment: Alignment.center,
                  width: 50,
                  child: AppText.bodySmall(
                    '${player['overallHitPercent'].toStringAsFixed(0)}%',
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Container(
                  alignment: Alignment.center,
                  width: 50,
                  child: AppText.bodySmall(
                    player['rounds'].toString(),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          children: [
            WorstBestRow(player: player),
            const VerticalGap.small(),
            RoundsRow(player: player),
          ],
        ),
      ),
    );
  }
}
