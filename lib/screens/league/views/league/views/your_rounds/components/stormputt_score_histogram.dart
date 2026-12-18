import 'dart:math';

import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/providers/league/active_league/your_rounds_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:syncfusion_flutter_charts/charts.dart';

class StormputtScoreHistogram extends StatelessWidget {
  const StormputtScoreHistogram({super.key});

  @override
  Widget build(BuildContext context) {
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) {
      return const SizedBox.shrink();
    }

    final yourRounds = context.watch<YourRoundsProvider>();
    final List<int> scores = yourRounds.yourRounds
        .map<int>((e) => (e['round'] as Map?)?['hits'] as int? ?? 0)
        .toList();
    if (scores.isEmpty) return const SizedBox.shrink();

    scores.sort();
    final double mean = scores.reduce((a, b) => a + b) / scores.length;
    final double median = scores.length.isOdd
        ? scores[scores.length ~/ 2].toDouble()
        : (scores[scores.length ~/ 2 - 1] + scores[scores.length ~/ 2]) / 2.0;
    final int personalBest = scores.last;
    final double stdDev = scores.length <= 1 ? 0 : _stdDev(scores, mean);

    final Map<int, int> freq = <int, int>{};
    for (final s in scores) {
      freq[s] = (freq[s] ?? 0) + 1;
    }
    final List<_ScoreBin> data =
        freq.entries
            .map((e) => _ScoreBin(score: e.key, count: e.value))
            .toList()
          ..sort((a, b) => a.score.compareTo(b.score));

    final int minScore = data.first.score;
    final int maxScore = data.last.score;

    return Container(
      width: double.infinity,
      padding: context.appDimensions.paddingCard,
      decoration: BoxDecoration(
        color: context.appColors.surface,
        borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
        boxShadow: const [
          BoxShadow(
            blurRadius: 12,
            spreadRadius: 0,
            offset: Offset(0, 4),
            color: Color(0x1A000000),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              AppText.bodySmall('Mean: ${mean.toStringAsFixed(1)}'),
              AppText.bodySmall('Median: ${median.toStringAsFixed(1)}'),
              AppText.bodySmall('PB: $personalBest'),
              AppText.bodySmall('Std dev: ${stdDev.toStringAsFixed(1)}'),
            ],
          ),
          const VerticalGap.small(),
          TickerMode(
            enabled: false,
            child: SfCartesianChart(
              key: const ValueKey<String>('storm-hist'),
              enableAxisAnimation: false,
              tooltipBehavior: TooltipBehavior(enable: false),
              legend: const Legend(
                isVisible: true,
                position: LegendPosition.bottom,
                toggleSeriesVisibility: false,
              ),
              primaryXAxis: NumericAxis(
                title: AxisTitle(
                  text: 'Score',
                  textStyle: context.appText.bodySmall,
                ),
                minimum: (minScore - 1).toDouble(),
                maximum: (maxScore + 1).toDouble(),
                interval: ((maxScore - minScore) <= 10) ? 1 : null,
              ),
              primaryYAxis: NumericAxis(
                title: AxisTitle(
                  text: 'Frequency',
                  textStyle: context.appText.bodySmall,
                ),
                interval: 1,
                minimum: 0,
              ),
              series: <CartesianSeries>[
                ColumnSeries<_ScoreBin, int>(
                  name: 'Rounds',
                  dataSource: data,
                  xValueMapper: (d, _) => d.score,
                  yValueMapper: (d, _) => d.count,
                  color: context.appColors.primary,
                  animationDuration: 0,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(4),
                    topRight: Radius.circular(4),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ScoreBin {
  final int score;
  final int count;
  _ScoreBin({required this.score, required this.count});
}

double _stdDev(List<int> values, double mean) {
  if (values.isEmpty) return 0;
  final double variance =
      values.map((v) => (v - mean) * (v - mean)).reduce((a, b) => a + b) /
      values.length;
  return sqrt(variance);
}
