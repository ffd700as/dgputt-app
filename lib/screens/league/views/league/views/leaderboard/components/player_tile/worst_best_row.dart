import 'package:dgputt/screens/league/views/league/views/components/worst_best_row_details.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class WorstBestRow extends StatelessWidget {
  final Map<String, dynamic> player;
  const WorstBestRow({super.key, required this.player});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        gradient: LinearGradient(
          colors: <Color>[
            context.appColors.errorMuted,
            context.appColors.primary.withValues(alpha: 0.4),
            context.appColors.successMutedStrong,
          ],
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Worst Round
          WorstBestRowDetails(
            hits: player['worstRoundHits'].toDouble(),
            percent: player['worstRoundPercent'],
            emoji: '😔',
          ),
          // Average
          WorstBestRowDetails(
            hits: player['avgHits'],
            percent: player['avgPercent'],
            emoji: '🙂',
            isAvg: true,
          ),
          // Best Round
          WorstBestRowDetails(
            hits: player['bestRoundHits'].toDouble(),
            percent: player['bestRoundPercent'],
            emoji: '🤩',
          ),
        ],
      ),
    );
  }
}
