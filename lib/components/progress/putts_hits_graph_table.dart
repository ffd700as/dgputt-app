import 'package:material_ui/material_ui.dart';
import 'package:syncfusion_flutter_charts/charts.dart';
import 'package:dgputt/models/hit_putt_data.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';

// import 'dart:math';

class PuttsHitsComparisonGraph extends StatefulWidget {
  final List<HitPuttData> data;
  final List<HitPuttData>? compareData;
  final Color primaryColor;
  final String lineSeriesName;
  final String? compareLineSeriesName;

  /// Heads the compare column in the table, where space is short.
  final String? compareColumnName;
  final int? minCategoryIndex;
  final int? maxCategoryIndex;

  /// Standard distance the first entry of [data] is from; 0 is 4 m.
  final int firstDistance;

  /// Only shows the table when there are putts from one or two distances,
  /// too few for a graph to show anything.
  final bool tableForFewDistances;

  const PuttsHitsComparisonGraph({
    super.key,
    required this.data,
    this.compareData,
    required this.primaryColor,
    required this.lineSeriesName,
    this.compareLineSeriesName,
    this.compareColumnName,
    this.minCategoryIndex,
    this.maxCategoryIndex,
    this.firstDistance = 0,
    this.tableForFewDistances = false,
  });

  @override
  PuttsHitsComparisonGraphState createState() =>
      PuttsHitsComparisonGraphState();
}

class PuttsHitsComparisonGraphState extends State<PuttsHitsComparisonGraph> {
  int _circleOption = 0; // 0 = C1, 1 = C2, 2 = All

  /// What the user picked; null until they do.
  bool? _pickedGraphView;

  bool get _fewDistances =>
      widget.tableForFewDistances &&
      widget.data.where((d) => d.putts > 0).length <= 2;

  bool get _isGraphView => !_fewDistances && (_pickedGraphView ?? true);

  bool _isMounted = true;
  bool _tearingDown = false;

  /// Entries of [list] from standard distance [start] up to [end].
  List<T> safeSublist<T>(List<T> list, int start, int end) {
    final int first = widget.firstDistance;
    final int safeStart = (start - first).clamp(0, list.length);
    final int safeEnd = (end - first).clamp(safeStart, list.length);
    if (safeStart >= safeEnd) return <T>[];
    return list.sublist(safeStart, safeEnd);
  }

  bool _hasPuttsAt(List<HitPuttData> list, int index) {
    if (index < 0 || index >= list.length) return false;
    return list[index].putts > 0;
  }

  /// Whether there’s any C1 data (indices 0–6, i.e. 4m–9m) in any period
  bool get _hasC1 {
    final bool mainHas = safeSublist(widget.data, 0, 6).any((d) => d.putts > 0);
    if (mainHas) return true;
    final compare = widget.compareData ?? const <HitPuttData>[];
    return safeSublist(compare, 0, 6).any((d) => d.putts > 0);
  }

  /// Whether there’s any C2 data (indices 6–11, i.e. 10m+) in any period
  bool get _hasC2 {
    final bool mainHas = safeSublist(
      widget.data,
      7,
      12,
    ).any((d) => d.putts > 0);
    if (mainHas) return true;
    final compare = widget.compareData ?? const <HitPuttData>[];
    return safeSublist(compare, 7, 12).any((d) => d.putts > 0);
  }

  List<HitPuttData> get _filteredData {
    if (widget.data.isEmpty) return [];
    final allData = widget.data;
    final c1Data = safeSublist(allData, 0, 7);
    final c2Data = safeSublist(allData, 6, 12);
    List<HitPuttData> result;
    if (_hasC1 && _hasC2) {
      if (_circleOption == 0) {
        result = c1Data;
      } else if (_circleOption == 1) {
        result = c2Data;
      } else {
        result = allData;
      }
    } else if (_hasC2) {
      _circleOption = 1;
      result = c2Data;
    } else {
      _circleOption = 0;
      result = c1Data;
    }
    // Exclude index 0 only if neither main nor compare has putts there
    if (result.isNotEmpty &&
        !_hasPuttsAt(result, 0) &&
        !_hasPuttsAt(widget.compareData ?? const <HitPuttData>[], 0)) {
      return result.sublist(1);
    }
    return result;
  }

  List<HitPuttData> get _filteredCompareData {
    if (widget.compareData == null || widget.compareData!.isEmpty) return [];
    final allData = widget.compareData!;
    final c1 = safeSublist(allData, 0, 7);
    final c2 = safeSublist(allData, 6, 12);
    List<HitPuttData> result;
    if (_hasC1 && _hasC2) {
      if (_circleOption == 0) {
        result = c1;
      } else if (_circleOption == 1) {
        result = c2;
      } else {
        result = allData;
      }
    } else if (_hasC2) {
      result = c2;
    } else {
      result = c1;
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    if (_tearingDown) return const SizedBox.shrink();
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) {
      return const SizedBox.shrink();
    }
    // Show C1/C2 toggle only if both C1 and C2 have data
    final bool showCircleToggle = _hasC1 && _hasC2;
    final filtered = _filteredData;
    final filteredCompare = _filteredCompareData;
    // final String mainLabel = widget.periods
    //    .firstWhere((p) => p['value'] == widget.selectedPeriod)['label']!;
    if (filtered.isEmpty && filteredCompare.isEmpty) {
      return const Center(child: Text('No data available'));
    }
    return Column(
      children: [
        if (!_fewDistances)
          ToggleButtons(
            isSelected: [_isGraphView, !_isGraphView],
            onPressed: (int index) {
              if (!_isMounted || !mounted) return;
              setState(() {
                _pickedGraphView = index == 0;
              });
            },
            children: const [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.bar_chart, size: 18),
                  SizedBox(width: 6),
                  Text('Graph'),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.table_chart, size: 18),
                  SizedBox(width: 6),
                  Text('Table'),
                ],
              ),
            ],
          ),
        const HorizontalGap.medium(),
        // C1/C2/All toggle
        if (showCircleToggle)
          ToggleButtons(
            isSelected: [
              _circleOption == 0,
              _circleOption == 1,
              _circleOption == 2,
            ],
            onPressed: (int index) {
              if (!_isMounted || !mounted) return;
              setState(() {
                _circleOption = index;
              });
            },
            children: const [Text('C1'), Text('C2'), Text('All')],
          ),
        const VerticalGap.medium(),
        // Graph or table view
        Offstage(
          // Kept alive but takes no room, so a short table stays short.
          offstage: !_isGraphView,
          child: TickerMode(
            enabled: false, // disable animations to avoid mutating disposed render objects
            child: SfCartesianChart(
              key: const ValueKey<String>('ph-chart'),
              enableAxisAnimation: false,
              tooltipBehavior: TooltipBehavior(
                enable: true,
                canShowMarker: true,
                activationMode: ActivationMode.singleTap,
                duration: 2500,
                builder:
                    (
                      dynamic data,
                      dynamic point,
                      dynamic series,
                      int pointIndex,
                      int seriesIndex,
                    ) {
                      final HitPuttData datum = data as HitPuttData;
                      final String seriesName = (series.name ?? '').toString();
                      final bool isPuttsSeries =
                          seriesName.toLowerCase() == 'putts';
                      final String valueLabel = isPuttsSeries
                          ? datum.putts.toString()
                          : datum.hitPercentage != null
                          ? '${datum.hitPercentage!.toStringAsFixed(1)}%'
                          : '-';
                      final String valueTitle = isPuttsSeries
                          ? 'Putts'
                          : seriesName;
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          vertical: 6,
                          horizontal: 8,
                        ),
                        decoration: BoxDecoration(
                          color: context.appColors.surface,
                          borderRadius: BorderRadius.circular(
                            context.appDimensions.radiusSmall,
                          ),
                          boxShadow: const [
                            BoxShadow(
                              blurRadius: 8,
                              offset: Offset(0, 2),
                              color: Color(0x1F000000),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              datum.dst,
                              style: context.appText.bodySmall.copyWith(
                                color: context.appColors.textMuted,
                              ),
                            ),
                            const VerticalGap.tiny(),
                            Text(
                              '$valueTitle: $valueLabel',
                              style: context.appText.bodySmall,
                            ),
                          ],
                        ),
                      );
                    },
              ),
              legend: const Legend(
                isVisible: true,
                position: LegendPosition.bottom,
                toggleSeriesVisibility: false,
              ),
              primaryXAxis: CategoryAxis(
                minimum: widget.minCategoryIndex?.toDouble(),
                maximum: widget.maxCategoryIndex?.toDouble(),
              ),
              primaryYAxis: NumericAxis(
                title: AxisTitle(
                  text: 'putts',
                  textStyle: context.appText.bodySmall,
                ),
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
                  dataSource: filtered.toList(),
                  xValueMapper: (d, _) => d.dst,
                  yValueMapper: (d, _) => d.putts,
                  color: widget.primaryColor,
                  name: 'Putts',
                  enableTooltip: true,
                  width: 0.6,
                  animationDuration: 0,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(4),
                    topRight: Radius.circular(4),
                  ),
                ),
                LineSeries<HitPuttData, String>(
                  dataSource: filtered
                      .where((d) => d.hitPercentage != null)
                      .toList(),
                  name: widget.lineSeriesName,
                  yAxisName: 'yAxis',
                  xValueMapper: (d, _) => d.dst,
                  yValueMapper: (d, _) => d.hitPercentage,
                  animationDuration: 0,
                  markerSettings: const MarkerSettings(
                    isVisible: true,
                    shape: DataMarkerType.circle,
                    width: 5,
                    height: 5,
                  ),
                  color: context.appColors.gameRunsjo,
                  enableTooltip: true,
                ),
                LineSeries<HitPuttData, String>(
                  dataSource: filteredCompare
                      .where((d) => d.hitPercentage != null)
                      .toList(),
                  name: widget.compareLineSeriesName ?? 'Compare',
                  yAxisName: 'yAxis',
                  xValueMapper: (d, _) => d.dst,
                  yValueMapper: (d, _) => d.hitPercentage,
                  animationDuration: 0,
                  markerSettings: const MarkerSettings(
                    isVisible: true,
                    shape: DataMarkerType.circle,
                    width: 5,
                    height: 5,
                  ),
                  color: context.appColors.textMuted,
                  enableTooltip: true,
                ),
              ],
            ),
          ),
        ),
        if (!_isGraphView) _table(filtered, filteredCompare),
      ],
    );
  }

  Widget _table(List<HitPuttData> data, List<HitPuttData> compare) {
    String percent(HitPuttData? d) => d?.hitPercentage == null
        ? '-'
        : '${d!.hitPercentage!.toStringAsFixed(1)}%';
    final Map<String, HitPuttData> compareByDst = {
      for (final HitPuttData d in compare) d.dst: d,
    };
    final DataTable table = DataTable(
      // A fourth column does not fit a phone with the usual spacing.
      columnSpacing: compare.isEmpty ? null : 16,
      horizontalMargin: compare.isEmpty ? null : 12,
      columns: [
        const DataColumn(label: Text('Dst')),
        const DataColumn(label: Text('putts')),
        const DataColumn(label: Text('% hits')),
        if (compare.isNotEmpty)
          DataColumn(
            label: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 96),
              child: Text(
                widget.compareColumnName ??
                    widget.compareLineSeriesName ??
                    'Compare',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
      ],
      rows: [
        for (final HitPuttData d in data)
          if (!_fewDistances ||
              d.putts > 0 ||
              (compareByDst[d.dst]?.putts ?? 0) > 0)
            DataRow(
              cells: [
                DataCell(Text(d.dst)),
                DataCell(Text('${d.putts}')),
                DataCell(Text(percent(d))),
                if (compare.isNotEmpty)
                  DataCell(Text(percent(compareByDst[d.dst]))),
              ],
            ),
      ],
    );
    // Shrinks instead of being cut off, with large text or on a small phone.
    return LayoutBuilder(
      builder: (context, box) => FittedBox(
        fit: BoxFit.scaleDown,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: box.maxWidth),
          child: table,
        ),
      ),
    );
  }

  @override
  void deactivate() {
    _tearingDown = true;
    super.deactivate();
  }

  @override
  void dispose() {
    _tearingDown = true;
    _isMounted = false;
    super.dispose();
  }
}
