import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:material_ui/material_ui.dart';
import 'package:syncfusion_flutter_charts/charts.dart';

class HitsPerSequenceChart extends StatefulWidget {
  final List<int> hits;
  final List<int> putts;
  final int maxSets;
  final bool showTitle;
  final List<int>? compareHits;
  final List<int>? comparePutts;
  final String? compareLabel;

  const HitsPerSequenceChart({
    super.key,
    required this.hits,
    required this.putts,
    this.maxSets = 10,
    this.showTitle = true,
    this.compareHits,
    this.comparePutts,
    this.compareLabel,
  });

  @override
  State<HitsPerSequenceChart> createState() => _HitsPerSequenceChartState();
}

class _HitsPerSequenceChartState extends State<HitsPerSequenceChart> {
  @override
  Widget build(BuildContext context) {
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) {
      return const SizedBox.shrink();
    }

    final data = _buildData();
    final compareData = _buildCompareData();
    if (data.isEmpty) return const SizedBox.shrink();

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
          if (widget.showTitle) ...[
            AppText.heading2('Hits per set'),
            const VerticalGap.small(),
          ],
          TickerMode(
            enabled: false,
            child: SfCartesianChart(
              key: const ValueKey<String>('seq-chart'),
              enableAxisAnimation: false,
              tooltipBehavior: TooltipBehavior(enable: false),
              legend: const Legend(
                isVisible: true,
                position: LegendPosition.bottom,
                toggleSeriesVisibility: false,
              ),
              primaryXAxis: const CategoryAxis(),
              primaryYAxis: NumericAxis(
                title: AxisTitle(
                  text: 'Putts',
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
                ColumnSeries<_SeqDatum, String>(
                  dataSource: data,
                  xValueMapper: (d, _) => d.label,
                  yValueMapper: (d, _) => d.putts,
                  name: 'Putts',
                  color: context.appColors.primary,
                  animationDuration: 0,
                  width: 0.6,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(4),
                    topRight: Radius.circular(4),
                  ),
                ),
                LineSeries<_SeqDatum, String>(
                  dataSource: data.where((d) => d.hitPct != null).toList(),
                  xValueMapper: (d, _) => d.label,
                  yValueMapper: (d, _) => d.hitPct,
                  yAxisName: 'yAxis',
                  name: 'Hit%',
                  color: context.appColors.secondary,
                  animationDuration: 0,
                  markerSettings: const MarkerSettings(
                    isVisible: true,
                    shape: DataMarkerType.circle,
                    width: 5,
                    height: 5,
                  ),
                ),
                if (compareData.isNotEmpty)
                  LineSeries<_SeqDatum, String>(
                    dataSource: compareData,
                    xValueMapper: (d, _) => d.label,
                    yValueMapper: (d, _) => d.hitPct,
                    yAxisName: 'yAxis',
                    name: widget.compareLabel ?? 'Compare',
                    color: context.appColors.textMuted,
                    animationDuration: 0,
                    markerSettings: const MarkerSettings(
                      isVisible: true,
                      shape: DataMarkerType.circle,
                      width: 5,
                      height: 5,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<_SeqDatum> _buildData() {
    if (widget.hits.isEmpty || widget.putts.isEmpty) return const [];
    final int len = widget.hits.length < widget.putts.length
        ? widget.hits.length
        : widget.putts.length;
    final int capped = len.clamp(0, widget.maxSets);
    final List<_SeqDatum> result = [];
    int remainingHits = 0;
    int remainingPutts = 0;

    for (int i = 0; i < len; i++) {
      final int h = widget.hits[i];
      final int p = widget.putts[i];
      if (i < capped) {
        result.add(
          _SeqDatum(
            label: 'Set ${i + 1}',
            putts: p,
            hitPct: p > 0 ? (h / p) * 100.0 : null,
          ),
        );
      } else {
        remainingHits += h;
        remainingPutts += p;
      }
    }

    if (remainingPutts > 0) {
      result.add(
        _SeqDatum(
          label: 'Set ${capped + 1}+',
          putts: remainingPutts,
          hitPct: (remainingHits / remainingPutts) * 100.0,
        ),
      );
    }

    return result;
  }

  List<_SeqDatum> _buildCompareData() {
    if (widget.compareHits == null || widget.comparePutts == null) {
      return const [];
    }
    if (widget.compareHits!.isEmpty || widget.comparePutts!.isEmpty) {
      return const [];
    }
    final int len = widget.compareHits!.length < widget.comparePutts!.length
        ? widget.compareHits!.length
        : widget.comparePutts!.length;
    final int capped = len.clamp(0, widget.maxSets);
    final List<_SeqDatum> result = [];
    int remainingHits = 0;
    int remainingPutts = 0;

    for (int i = 0; i < len; i++) {
      final int h = widget.compareHits![i];
      final int p = widget.comparePutts![i];
      if (i < capped) {
        result.add(
          _SeqDatum(
            label: 'Set ${i + 1}',
            putts: p,
            hitPct: p > 0 ? (h / p) * 100.0 : null,
          ),
        );
      } else {
        remainingHits += h;
        remainingPutts += p;
      }
    }

    if (remainingPutts > 0) {
      result.add(
        _SeqDatum(
          label: 'Set ${capped + 1}+',
          putts: remainingPutts,
          hitPct: (remainingHits / remainingPutts) * 100.0,
        ),
      );
    }

    return result;
  }
}

class _SeqDatum {
  final String label;
  final int putts;
  final double? hitPct;

  _SeqDatum({required this.label, required this.putts, required this.hitPct});
}
