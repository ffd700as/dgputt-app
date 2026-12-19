import 'package:material_ui/material_ui.dart';
import 'package:dgputt/components/progress/variant_stats_tile.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class VariantStatsCard extends StatelessWidget {
  final List<Map<String, dynamic>> statsList;
  final String selectedGame;
  final List<String?> dst;
  final Color color;

  const VariantStatsCard({
    super.key,
    required this.statsList,
    required this.selectedGame,
    required this.dst,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ExpansionTile(
        title: AppText.body('Game variations', fontWeight: FontWeight.bold),
        iconColor: context.appColors.textPrimary,
        initiallyExpanded: true,
        children: [
          VariantStatsTile(
            statsList: statsList,
            selectedGame: selectedGame,
            dst: dst,
            color: color,
          ),
        ],
      ),
    );
  }
}
