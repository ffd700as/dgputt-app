import 'package:material_ui/material_ui.dart';
import 'package:syncfusion_flutter_charts/charts.dart';
import 'package:dgputt/models/hit_putt_data.dart';

/// Bar chart showing average points (distance * 5 * hit-percentage) for Jyly.
class JylyPointsBarChart extends StatelessWidget {
  final List<HitPuttData> data;
  final Color primaryColor;

  const JylyPointsBarChart({
    super.key,
    required this.data,
    required this.primaryColor,
  });

  @override
  Widget build(BuildContext context) {
    return SfCartesianChart(
      primaryXAxis: const CategoryAxis(title: AxisTitle(text: 'Distance')),
      primaryYAxis: const NumericAxis(title: AxisTitle(text: 'Avg. points')),
      series: <ColumnSeries<HitPuttData, String>>[
        ColumnSeries<HitPuttData, String>(
          color: primaryColor,
          dataSource: data.length > 7 ? data.sublist(1, 7) : data,
          xValueMapper: (HitPuttData d, _) => d.dst,
          yValueMapper: (HitPuttData d, int idx) {
            if (d.hitPercentage == null) return 0.0;
            // For sublist (indices 1-6), idx 0 == 5m, idx 1 == 6m, ..., idx 5 == 10m
            final meters = idx + 5;
            return meters * 5 * (d.hitPercentage! / 100);
          },
          dataLabelSettings: DataLabelSettings(
            isVisible: true,
            textStyle: TextStyle(color: primaryColor),
          ),
          dataLabelMapper: (HitPuttData d, int idx) {
            if (d.hitPercentage == null) return '';
            // For sublist (indices 1-6), idx 0 == 5m, idx 1 == 6m, ..., idx 5 == 10m
            final meters = idx + 5;
            final points = meters * 5 * (d.hitPercentage! / 100);
            return points.toStringAsFixed(1);
          },
        ),
      ],
    );
  }
}
