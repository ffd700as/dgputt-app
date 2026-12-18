import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:syncfusion_flutter_charts/charts.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class JylyLiveRating extends StatelessWidget {
  final dynamic data;
  final List rounds;
  final double average, standardDeviation;

  JylyLiveRating({super.key, this.data})
    : rounds = _sortedRounds(data),
      average = _average(data),
      standardDeviation = _standardDeviation(data, _average(data));

  static List _sortedRounds(dynamic data) {
    List rounds = [];
    Map? roundsData = data['rounds'];
    if (roundsData == null) {
      return [];
    }
    roundsData.forEach((index, data) {
      rounds.add({'dateTime': data['dateTime'], 'score': data['score']});
    });

    rounds.sort(
      (a, b) =>
          DateTime.parse(b['dateTime'])
              .compareTo(DateTime.parse(a['dateTime'])),
    );

    return rounds;
  }

  static double _average(dynamic data) {
    if (_sortedRounds(data).isEmpty) {
      return 0;
    }
    List rounds = _sortedRounds(data);
    return rounds.map((round) => round['score']).reduce((a, b) => a + b) /
        rounds.length;
  }

  static double _standardDeviation(dynamic data, double average) {
    if (_sortedRounds(data).isEmpty) {
      return 0;
    }
    List rounds = _sortedRounds(data);
    double variance =
        rounds
            .map((round) => pow(round['score'] - average, 2))
            .reduce((a, b) => a + b) /
        rounds.length;
    return sqrt(variance);
  }

  static List<ChartData> _chartData(
    dynamic data,
    double average,
    double standardDeviation,
  ) {
    List rounds = _sortedRounds(data);

    return rounds.asMap().entries.map((entry) {
      int roundNumber = entry.key;
      Map round = entry.value;

      int score = round['score'];

      final bool isValid =
          !(score < average - 100 || score > average + 2.5 * standardDeviation);

      return ChartData(roundNumber, score, isValid);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ExpansionTile(
        backgroundColor: context.gameColors.jyly,
        collapsedBackgroundColor: context.gameColors.jyly,
        title: AppText.heading2(
          'Live Rating',
          color: context.appColors.onSecondary,
        ),
        trailing: SizedBox(
          width: 100,
          height: 100,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              AppText.heading2(
                data['liveRating'].toString(),
                color: context.appColors.onSecondary,
              ),
              Baseline(
                baseline: 0,
                baselineType: TextBaseline.alphabetic,
                child: Container(
                  height: 14,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 2,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(50),
                    color:
                        (data['liveRating'] - data['previousLiveRating']) >= 0
                        ? context.appColors.success
                        : context.appColors.error,
                  ),
                  child: Text(
                    (data['liveRating'] - data['previousLiveRating'])
                        .toString(),
                    style: context.appText.label
                        .copyWith(color: context.appColors.onSecondary)
                        .copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
        children: [
          const AboutJylyRating(),
          JylyRatingRoundsGraph(
            average: average,
            chartData: _chartData(data, average, standardDeviation),
          ),
          JylyRatingRoundsTable(
            rounds: rounds,
            average: average,
            standardDeviation: standardDeviation,
          ),
        ],
      ),
    );
  }
}

class JylyRatingRoundsTable extends StatelessWidget {
  const JylyRatingRoundsTable({
    super.key,
    required this.rounds,
    required this.average,
    required this.standardDeviation,
  });

  final List rounds;
  final double average;
  final double standardDeviation;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ExpansionTile(
        leading: const Icon(Icons.table_rows_rounded),
        title: AppText.body('Rating Rounds', context: context),
        children: [
          DataTable(
            columnSpacing: context.appView.logicalWidth * 0.05,
            headingRowHeight: 20,
            headingTextStyle: context.appText.bodySmall.copyWith(
              fontWeight: FontWeight.bold,
              color: context.appColors.onSecondary,
            ),
            headingRowColor: WidgetStateProperty.resolveWith(
              (_) => context.appColors.secondary,
            ),
            dataTextStyle: context.appText.bodySmall,
            columns: const [
              DataColumn(label: Text('')),
              DataColumn(label: Text('Date&Time')),
              DataColumn(label: Text('Score')),
              DataColumn(label: Text('Avg diff')),
            ],
            rows: List<DataRow>.generate(rounds.length, (index) {
              int score = rounds[index]['score'];
              Color color;
              if (score < average - 100 ||
                  score > average + 2.5 * standardDeviation) {
                color = context.appColors.errorMuted;
              } else {
                color = context.appColors.surface;
              }
              String formattedDate = DateFormat('yyyy-MM-dd\nkk:mm')
                  .format(DateTime.parse(rounds[index]['dateTime']));

              // Calculate the difference between the score and the average
              double difference = score - average;
              // Decide the color based on the difference
              Color differenceColor = difference < 0
                  ? context.appColors.error
                  : context.appColors.success;
              // Format the difference as a string with the correct sign
              String differenceString = difference < 0
                  ? difference.toStringAsFixed(0)
                  : "+${difference.toStringAsFixed(0)}";
              return DataRow(
                color: WidgetStateProperty.resolveWith((_) => color),
                cells: [
                  DataCell(Text((index + 1).toString())),
                  DataCell(Text(formattedDate)),
                  DataCell(
                    AppText.bodySmall(
                      '${rounds[index]['score']}',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  DataCell(
                    Text(
                      differenceString,
                      style: TextStyle(color: differenceColor),
                    ),
                  ),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }
}

class JylyRatingRoundsGraph extends StatelessWidget {
  const JylyRatingRoundsGraph({
    super.key,
    required this.average,
    required this.chartData,
  });

  final double average;
  final List<ChartData> chartData;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ExpansionTile(
        initiallyExpanded: true,
        leading: const Icon(Icons.bar_chart_rounded),
        title: AppText.body('Graph', context: context),
        children: [
          SfCartesianChart(
            margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 0),
            primaryXAxis: const NumericAxis(interval: 1),
            primaryYAxis: NumericAxis(
              plotBands: [
                PlotBand(
                  start: average,
                  end: average,
                  opacity: 0.5,
                  borderColor: context.appColors.secondary,
                  borderWidth: 2,
                  associatedAxisStart: 0,
                  associatedAxisEnd: 20,
                ),
              ],
            ),
            series: <CartesianSeries>[
              ScatterSeries<ChartData, int>(
                dataSource: chartData,
                xValueMapper: (ChartData data, _) =>
                    chartData.length - data.roundNumber,
                yValueMapper: (ChartData data, _) => data.score,
                pointColorMapper: (ChartData data, _) => data.isValid
                    ? context.appColors.success
                    : context.appColors.error,
                markerSettings: const MarkerSettings(height: 6, width: 6),
                enableTooltip: true,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class AboutJylyRating extends StatelessWidget {
  const AboutJylyRating({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ExpansionTile(
        leading: const Icon(Icons.info_outline),
        title: AppText.body('About JYLY Rating System', context: context),
        children: [
          AppText.bodySmall(
            'Your JYLY Live Rating is calculated from the following:',
            fontWeight: FontWeight.bold,
          ),
          AppText.bodySmall(
            '• The latest 20 rounds\n• Rounds within 1 year\n• Rounds with a score of 100 below average are not counted\n• Rounds with 2.5 standarddiviation or more are not counted\n• With at least 9 legal rounds, the latest 25% are counted x2',
          ),
        ],
      ),
    );
  }
}

class ChartData {
  ChartData(this.roundNumber, this.score, this.isValid);
  final int roundNumber;
  final int score;
  final bool isValid;
}
