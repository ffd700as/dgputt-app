import 'package:dgputt/providers/league/active_league/your_rounds_provider.dart';
import 'package:dgputt/screens/league/views/league/views/components/worst_best_row_details.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class SummaryCardWorstBest extends StatelessWidget {
  const SummaryCardWorstBest({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.read<YourRoundsProvider>();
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
            hits: provider.worstRoundHits.toDouble(),
            percent: provider.worstRoundPercent,
            emoji: '😔',
          ),
          // Average
          WorstBestRowDetails(
            hits: provider.avgHits,
            percent: provider.avgPercent,
            emoji: '🙂',
            isAvg: true,
          ),
          // Best Round
          WorstBestRowDetails(
            hits: provider.bestRoundHits.toDouble(),
            percent: provider.bestRoundPercent,
            emoji: '🤩',
          ),
        ],
      ),
    );
  }
}
