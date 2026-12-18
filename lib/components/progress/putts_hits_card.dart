import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/providers/progress_games_provider.dart';
import 'package:dgputt/components/progress/putts_hits_graph_table.dart';
import 'package:dgputt/models/hit_putt_data.dart';
import 'package:dgputt/components/progress/jyly_points_bar_chart.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';

class PuttsHitsCard extends StatelessWidget {
  final List<HitPuttData> data;
  final List<HitPuttData> compareData;
  final Color color;

  const PuttsHitsCard({
    super.key,
    required this.data,
    required this.compareData,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final gamesProvider = Provider.of<ProgressGamesProvider>(context);

    return Card(
      child: ExpansionTile(
        title: AppText.body("Putts and hits", fontWeight: FontWeight.bold),
        initiallyExpanded: true,
        iconColor: context.appColors.textPrimary,
        children: [
          PuttsHitsComparisonGraph(
            data: data,
            compareData: compareData,
            primaryColor: color,
            lineSeriesName: 'hit%',
            compareLineSeriesName: 'all games hit%',
          ),
          // Add points graph only for Jyly game
          if (gamesProvider.selectedGame == 'jyly') ...[
            const VerticalGap.medium(),
            JylyPointsBarChart(data: data, primaryColor: color),
          ],
        ],
      ),
    );
  }
}
