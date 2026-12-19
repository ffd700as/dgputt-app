import 'package:dgputt/constants/constants.dart';
import 'package:dgputt/models/hit_putt_data.dart';
import 'package:material_ui/material_ui.dart';
import 'package:syncfusion_flutter_charts/charts.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class JylyStats extends StatelessWidget {
  final dynamic data;
  final List dst;
  const JylyStats({super.key, this.data, required this.dst});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ExpansionTile(
        title: AppText.heading2('Stats per distance'),
        children: [
          PointsPerDstChart(data: data, dst: dst),
          HitsAndPuttsChart(data: data, dst: dst),
        ],
      ),
    );
  }
}

class HitsAndPuttsChart extends StatelessWidget {
  final dynamic data;
  final List dst;
  const HitsAndPuttsChart({super.key, this.data, required this.dst});

  @override
  Widget build(BuildContext context) {
    List<HitPuttData> hitsAndPuttsChartData() {
      List hitsPerDst = data['hitsPerDst'];
      List puttsPerDst = data['puttsPerDst'];

      List<HitPuttData> chartData = [];

      for (int i = 1; i <= 6; i++) {
        double? hitPercentage;

        if (puttsPerDst[i] != 0) {
          hitPercentage = (hitsPerDst[i] / puttsPerDst[i]) * 100;
        }

        chartData.add(
          HitPuttData(
            dst: dst[i],
            putts: puttsPerDst[i],
            hitPercentage: hitPercentage,
          ),
        );
      }

      return chartData;
    }

    return Card(
      child: SfCartesianChart(
        title: ChartTitle(
          text: 'Putts and %hits',
          textStyle: context.appText.bodySmall,
        ),
        tooltipBehavior: TooltipBehavior(
          enable: true,
          decimalPlaces: 1,
          format: 'point.x: point.y',
        ),
        legend: const Legend(isVisible: true, position: LegendPosition.bottom),
        primaryXAxis: const CategoryAxis(),
        primaryYAxis: NumericAxis(
          title: AxisTitle(text: 'putts', textStyle: context.appText.bodySmall),
        ),
        axes: <ChartAxis>[
          NumericAxis(
            name: 'yAxis',
            title: AxisTitle(
              text: '% hits',
              textStyle: context.appText.bodySmall,
            ),
            opposedPosition: true,
            minimum: 0,
            maximum: 100,
            interval: 25,
          ),
        ],
        series: <CartesianSeries>[
          ColumnSeries<HitPuttData, String>(
            color: kDarkPurpleC.withValues(alpha: 0.69),
            legendItemText: 'Putts',
            name: 'putts',
            dataSource: hitsAndPuttsChartData(),
            xValueMapper: (HitPuttData data, _) => data.dst,
            yValueMapper: (HitPuttData data, _) => data.putts,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(4),
              topRight: Radius.circular(4),
            ),
          ),
          LineSeries<HitPuttData, String>(
            dataSource: hitsAndPuttsChartData()
                .where((data) => data.hitPercentage != null)
                .toList(),
            legendItemText: '%hits',
            color: context.appColors.secondary,
            yAxisName: 'yAxis',
            xValueMapper: (HitPuttData data, _) => data.dst,
            yValueMapper: (HitPuttData data, _) => data.hitPercentage!,
            markerSettings: const MarkerSettings(
              isVisible: true,
              shape: DataMarkerType.circle,
              width: 5,
              height: 5,
            ),
            name: '%hits',
          ),
        ],
      ),
    );
  }
}

class PointsPerDstChart extends StatelessWidget {
  List<PuttPointData> pointsPerDstChartData() {
    List hitsPerDst = data['hitsPerDst'];
    List puttsPerDst = data['puttsPerDst'];
    List<int> distances = [5, 6, 7, 8, 9, 10];

    List<PuttPointData> chartData = [];

    for (int i = 1; i <= distances.length; i++) {
      int distance = distances[i - 1];

      // Get hits and putts for the corresponding distance.
      int hits = hitsPerDst[i];
      int puttsForDistance = puttsPerDst[i];

      int totalPointsForDistance = hits * distance;
      String averagePointsPerSet =
          (totalPointsForDistance /
                  (puttsForDistance == 0 ? 1 : puttsForDistance) *
                  5)
              .toStringAsFixed(1);
      chartData.add(
        PuttPointData(dst: dst[i], points: double.parse(averagePointsPerSet)),
      );
    }

    return chartData;
  }

  final dynamic data;
  final List dst;
  const PointsPerDstChart({super.key, this.data, required this.dst});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: SfCartesianChart(
        title: ChartTitle(text: 'Points', textStyle: context.appText.bodySmall),
        tooltipBehavior: TooltipBehavior(
          enable: true,
          decimalPlaces: 1,
          format: 'point.x: point.y',
        ),
        legend: const Legend(isVisible: true, position: LegendPosition.bottom),
        primaryXAxis: const CategoryAxis(),
        primaryYAxis: NumericAxis(
          title: AxisTitle(
            text: 'points',
            textStyle: context.appText.bodySmall,
          ),
        ),
        series: <CartesianSeries>[
          ColumnSeries<PuttPointData, String>(
            dataLabelSettings: const DataLabelSettings(
              isVisible: true,
              angle: -45,
            ),
            color: context.appColors.secondary.withValues(alpha: 0.69),
            legendItemText: 'Points',
            name: 'points',
            dataSource: pointsPerDstChartData(),
            xValueMapper: (PuttPointData data, _) => data.dst,
            yValueMapper: (PuttPointData data, _) => data.points,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(4),
              topRight: Radius.circular(4),
            ),
          ),
        ],
      ),
    );
  }
}
