import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:syncfusion_flutter_charts/charts.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

/// Line chart showing Jyly round scores as a function of date.
class JylyRoundScoresChart extends StatelessWidget {
  final dynamic rounds; // Accepts Map or List
  final Color primaryColor;

  const JylyRoundScoresChart({
    super.key,
    required this.rounds,
    required this.primaryColor,
  });

  @override
  Widget build(BuildContext context) {
    // If rounds is a Map, convert to list of values; otherwise, use as list
    final roundList = rounds is Map
        ? rounds.values.toList()
        : (rounds is List ? rounds : []);
    final chartData = roundList
        .where((r) => r['dateTime'] != null && r['score'] != null)
        .toList();
    chartData.sort((a, b) {
      DateTime? dateA;
      DateTime? dateB;
      final rawA = a['dateTime'];
      final rawB = b['dateTime'];
      if (rawA is DateTime) {
        dateA = rawA;
      } else {
        try {
          dateA = DateTime.parse(rawA.toString());
        } catch (_) {}
      }
      if (rawB is DateTime) {
        dateB = rawB;
      } else {
        try {
          dateB = DateTime.parse(rawB.toString());
        } catch (_) {}
      }
      if (dateA == null && dateB == null) return 0;
      if (dateA == null) return 1;
      if (dateB == null) return -1;
      return dateA.compareTo(dateB);
    });

    DateTime? firstDate;
    if (chartData.isNotEmpty) {
      final rawFirst = chartData.first['dateTime'];
      if (rawFirst is DateTime) {
        firstDate = rawFirst;
      } else {
        try {
          firstDate = DateTime.parse(rawFirst.toString());
        } catch (_) {}
      }
    }

    final avg = chartData.isNotEmpty
        ? chartData
                  .map((r) => (r['score'] as num).toDouble())
                  .reduce((a, b) => a + b) /
              chartData.length
        : 0.0;

    final List<dynamic> lineData = (firstDate != null)
        ? [
            {
              'dateTime': firstDate.subtract(const Duration(days: 7)),
              'score': avg,
            },
            ...chartData,
          ]
        : chartData;

    return SizedBox(
      child: SfCartesianChart(
        primaryXAxis: DateTimeAxis(
          title: const AxisTitle(text: 'Date'),
          maximum: DateTime.now(),
          dateFormat: DateFormat('MMM-yy'),
        ),
        primaryYAxis: const NumericAxis(title: AxisTitle(text: 'Score')),
        series: <CartesianSeries<dynamic, dynamic>>[
          ScatterSeries<dynamic, DateTime>(
            dataSource: chartData,
            xValueMapper: (r, _) {
              final raw = r['dateTime'];
              if (raw == null) return null;
              if (raw is DateTime) return raw;
              try {
                return DateTime.parse(raw.toString());
              } catch (_) {
                return null;
              }
            },
            yValueMapper: (r, _) =>
                (r['score'] is num) ? (r['score'] as num).toDouble() : 0.0,
            pointColorMapper: (r, _) {
              final score = (r['score'] is num)
                  ? (r['score'] as num).toDouble()
                  : 0.0;
              return score < avg - 100
                  ? context.appColors.error
                  : context.appColors.success;
            },
            markerSettings: const MarkerSettings(isVisible: true),
            dataLabelSettings: const DataLabelSettings(isVisible: false),
          ),
          LineSeries<dynamic, DateTime>(
            dataSource: lineData,
            xValueMapper: (r, _) {
              final raw = r['dateTime'];
              if (raw == null) return null;
              if (raw is DateTime) return raw;
              try {
                return DateTime.parse(raw.toString());
              } catch (_) {
                return null;
              }
            },
            yValueMapper: (_, __) => avg,
            color: Colors.blue,
            width: 2,
            markerSettings: const MarkerSettings(isVisible: false),
            dataLabelSettings: const DataLabelSettings(isVisible: false),
          ),
        ],
      ),
    );
  }
}
