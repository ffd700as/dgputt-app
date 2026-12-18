import 'package:material_ui/material_ui.dart';
import 'package:fl_chart/fl_chart.dart';

/// A column graph showing score frequency per selected game variant
class ScoreFrequencyGraph extends StatelessWidget {
  final List<dynamic> allRounds;
  final String selectedGame;
  final List<String> variantList;
  final Color color;

  const ScoreFrequencyGraph({
    super.key,
    required this.allRounds,
    required this.selectedGame,
    required this.variantList,
    required this.color,
  });

  /// Extracts score counts for rounds matching game + variants
  Map<int, int> _buildScoreFrequency() {
    final freq = <int, int>{};

    for (final dynamic round in allRounds) {
      // Each element should be a map holding the round fields directly.
      if (round is! Map) continue;

      final game = round['game'];
      if (game is! String || !game.startsWith(selectedGame)) continue;
      if (!variantList.any((variant) => game.endsWith(variant))) continue;

      final score = round['score'];
      if (score is int) {
        freq[score] = (freq[score] ?? 0) + 1;
      }
    }

    return freq;
  }

  @override
  Widget build(BuildContext context) {
    final freq = _buildScoreFrequency();
    if (freq.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16.0),
        child: Text('No scores available.'),
      );
    }

    final sortedKeys = freq.keys.toList()..sort();
    final maxCount = freq.values.reduce((a, b) => a > b ? a : b);

    return SizedBox(
      height: 220,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        child: BarChart(
          BarChartData(
            alignment: BarChartAlignment.spaceAround,
            maxY: (maxCount + 1).toDouble(),
            barTouchData: BarTouchData(enabled: false),
            titlesData: FlTitlesData(
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 30,
                  interval: 1,
                  getTitlesWidget: (v, _) => Text(v.toInt().toString()),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  interval: 1,
                  getTitlesWidget: (v, _) => Text(v.toInt().toString()),
                ),
              ),
              topTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              rightTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
            ),
            gridData: const FlGridData(show: false),
            borderData: FlBorderData(show: false),
            barGroups: sortedKeys
                .map((score) {
                  final intScore = int.tryParse(score.toString());
                  if (intScore == null) return null;
                  return BarChartGroupData(
                    x: intScore,
                    barRods: [
                      BarChartRodData(
                        toY: freq[score]!.toDouble(),
                        color: color,
                        width: 12,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ],
                  );
                })
                .whereType<BarChartGroupData>()
                .toList(),
          ),
        ),
      ),
    );
  }
}
