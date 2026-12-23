import 'package:material_ui/material_ui.dart';
import 'package:syncfusion_flutter_charts/charts.dart';
import 'package:intl/intl.dart';

// Month letter helper for compact axis labels
const _monthLetters = [
  '',
  'J',
  'F',
  'M',
  'A',
  'M',
  'J',
  'J',
  'A',
  'S',
  'O',
  'N',
  'D',
];
String monthLetter(DateTime dt) => _monthLetters[dt.month];

class LineSeriesSpec {
  final String yKey;
  final Color color;
  final String name;

  LineSeriesSpec({required this.yKey, required this.color, required this.name});
}

class SimpleProgressGraph extends StatefulWidget {
  final List<Map<String, dynamic>> dataSource;
  final String title;
  final String xKey;
  final String columnYKey;
  final Color columnColor;
  final String columnName;
  final List<LineSeriesSpec> lines;
  final bool monthLetterLabel;

  const SimpleProgressGraph({
    super.key,
    required this.dataSource,
    this.title = '',
    required this.xKey,
    required this.columnYKey,
    this.columnColor = Colors.blue,
    this.columnName = 'Putts',
    this.lines = const [],
    this.monthLetterLabel = false,
  });

  @override
  SimpleProgressGraphState createState() => SimpleProgressGraphState();
}

class SimpleProgressGraphState extends State<SimpleProgressGraph> {
  @override
  Widget build(BuildContext context) {
    if (widget.dataSource.isEmpty) {
      return const Center(child: Text("No data to display"));
    }

    bool showAsPercent = false;
    if (widget.lines.isNotEmpty) {
      final firstLineKey = widget.lines.first.yKey;
      for (var datum in widget.dataSource) {
        final v = datum[firstLineKey];
        if (v is num && v > 0 && v < 1) {
          showAsPercent = true;
          break;
        }
      }
    }

    double? percentMin, valMin;
    double? percentMax, valMax;
    if (showAsPercent || !showAsPercent) {
      List<double> values = [];
      for (var line in widget.lines) {
        for (var datum in widget.dataSource) {
          final v = datum[line.yKey];
          double? numVal;
          if (v is int) {
            numVal = v.toDouble();
          } else if (v is double) {
            numVal = v;
          } else if (v is String) {
            numVal = double.tryParse(v);
          }
          if (numVal != null) {
            values.add(numVal);
          }
        }
      }
      if (values.isNotEmpty) {
        valMin = values.reduce((a, b) => a < b ? a : b);
        valMax = values.reduce((a, b) => a > b ? a : b);
      }
    }

    double? percentInterval;
    if (valMin != null && valMax != null) {
      final range = valMax - valMin;
      if (showAsPercent) {
        percentInterval = range < 0.20 ? 0.05 : 0.1;
      } else {
        // Interval logic for scores (putts or other counts)
        if (range <= 10) {
          percentInterval = 1;
        } else if (range <= 25) {
          percentInterval = 5;
        } else if (range <= 100) {
          percentInterval = 10;
        } else if (range <= 250) {
          percentInterval = 25;
        } else if (range <= 500) {
          percentInterval = 50;
        } else if (range <= 1000) {
          percentInterval = 100;
        } else {
          percentInterval = 250;
        }
      }

      double snapToStepDown(double value, double step) {
        return (value / step).floorToDouble() * step;
      }

      double snapToStepUp(double value, double step) {
        return (value / step).ceilToDouble() * step;
      }

      final step = percentInterval;
      percentMin = snapToStepDown(valMin, step);
      percentMax = snapToStepUp(valMax, step);
      if (percentMax == valMax) {
        percentMax += step / 20;
      }
    }

    final validColumnDataSource = widget.dataSource.where((datum) {
      final xVal = datum[widget.xKey];
      final yVal = datum[widget.columnYKey];
      return xVal != null && yVal != null && yVal is num;
    }).toList();

    final columnSeries = ColumnSeries<Map<String, dynamic>, String>(
      dataSource: validColumnDataSource,
      xValueMapper: (datum, _) => datum[widget.xKey]?.toString() ?? '',
      yValueMapper: (datum, _) => datum[widget.columnYKey] as num?,
      color: widget.columnColor,
      name: widget.columnName,
      width: 0.6,
      borderRadius: const BorderRadius.only(
        topLeft: Radius.circular(4),
        topRight: Radius.circular(4),
      ),
    );

    final lineSeries = widget.lines.map((line) {
      final validLineDataSource = widget.dataSource.where((datum) {
        final xVal = datum[widget.xKey];
        final yVal = datum[line.yKey];
        if (xVal == null || yVal == null) return false;
        if (yVal is num) return true;
        if (yVal is String) return double.tryParse(yVal) != null;
        return false;
      }).toList();

      return LineSeries<Map<String, dynamic>, String>(
        dataSource: validLineDataSource,
        xValueMapper: (datum, _) => datum[widget.xKey]?.toString() ?? '',
        yValueMapper: (datum, _) {
          final v = datum[line.yKey];
          if (v is int || v is double) return v;
          if (v is String) return num.tryParse(v);
          return null;
        },
        name: line.name,
        yAxisName: 'scoreAxis',
        markerSettings: const MarkerSettings(isVisible: true),
      );
    }).toList();

    return SfCartesianChart(
      title: ChartTitle(text: widget.title, alignment: ChartAlignment.near),
      tooltipBehavior: TooltipBehavior(
        enable: true,
        header: '',
        format: 'point.x: point.y',
      ),
      primaryXAxis: CategoryAxis(
        maximumLabels: 12,
        labelIntersectAction: AxisLabelIntersectAction.none,
        axisLabelFormatter: widget.monthLetterLabel
            ? (AxisLabelRenderDetails details) {
                try {
                  final label = details.text;
                  // Take last two chars as month number
                  String lastTwo = label.length >= 2
                      ? label.substring(label.length - 2)
                      : label;
                  final monthNum = int.tryParse(lastTwo);
                  if (monthNum != null &&
                      monthNum >= 1 &&
                      monthNum <= 12 &&
                      monthNum < _monthLetters.length) {
                    return ChartAxisLabel(
                      _monthLetters[monthNum],
                      details.textStyle,
                    );
                  }
                  // Fallback to default label
                  return ChartAxisLabel(label, details.textStyle);
                } catch (e) {
                  return ChartAxisLabel(details.text, details.textStyle);
                }
              }
            : null,
      ),
      primaryYAxis: const NumericAxis(title: AxisTitle(text: 'Putts')),
      axes: <ChartAxis>[
        if (widget.lines.isNotEmpty)
          NumericAxis(
            name: 'scoreAxis',
            title: AxisTitle(text: showAsPercent ? 'Percentage' : 'Score'),
            opposedPosition: true,
            numberFormat: showAsPercent ? NumberFormat.percentPattern() : null,
            // minimum: showAsPercent && percentMin != null ? percentMin : null,
            // maximum: showAsPercent && percentMax != null ? percentMax : null,
            minimum: percentMin,
            maximum: percentMax,
            interval: percentInterval,
          ),
      ],
      legend: const Legend(isVisible: true, position: LegendPosition.bottom),
      series: <CartesianSeries>[columnSeries, ...lineSeries],
    );
  }
}
