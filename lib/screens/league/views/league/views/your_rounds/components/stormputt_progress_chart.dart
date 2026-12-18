import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/providers/league/active_league/your_rounds_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:syncfusion_flutter_charts/charts.dart';
import 'package:intl/intl.dart';

class StormputtProgressChart extends StatelessWidget {
  const StormputtProgressChart({super.key});

  @override
  Widget build(BuildContext context) {
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) {
      return const SizedBox.shrink();
    }

    final provider = context.watch<YourRoundsProvider>();
    final rounds = provider.sortedRoundsDate; // already sorted by date desc
    if (rounds.isEmpty) return const SizedBox.shrink();

    // Group by event (id) and average hit% per event; sort by date ascending.
    final Map<String, _EventAgg> agg = {};
    for (final r in rounds) {
      final String? eventId = r['id'] as String?;
      if (eventId == null) continue;
      final String? dateStr = r['date'] as String?;
      final Map? roundMap = r['round'] as Map?;
      if (roundMap == null) continue;
      final List<dynamic>? hitsSeq = roundMap['hitsPerSequence'] as List?;
      final List<dynamic>? puttsSeq = roundMap['puttsPerSequence'] as List?;
      final int hits = (hitsSeq != null && hitsSeq.isNotEmpty)
          ? hitsSeq.fold<int>(0, (sum, e) => sum + ((e as num?)?.toInt() ?? 0))
          : (roundMap['hits'] as int?) ?? 0;
      final int putts = (puttsSeq != null && puttsSeq.isNotEmpty)
          ? puttsSeq.fold<int>(0, (sum, e) => sum + ((e as num?)?.toInt() ?? 0))
          : (roundMap['putts'] as int?) ?? 0;
      if (putts == 0) continue;
      final DateTime dt =
          DateTime.tryParse(dateStr ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0);
      final evAgg = agg.putIfAbsent(eventId, () => _EventAgg(date: dt));
      evAgg.date = dt;
      evAgg.sumPct += (hits / putts) * 100.0;
      evAgg.rounds += 1;
    }

    final List<_ProgressPoint> points =
        agg.values
            .map(
              (a) => _ProgressPoint(
                date: a.date,
                pct: a.rounds > 0 ? a.sumPct / a.rounds : 0,
              ),
            )
            .toList()
          ..sort((a, b) => a.date.compareTo(b.date));

    if (points.isEmpty) return const SizedBox.shrink();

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
          const VerticalGap.small(),
          TickerMode(
            enabled: false,
            child: SfCartesianChart(
              key: const ValueKey<String>('storm-progress'),
              enableAxisAnimation: false,
              tooltipBehavior: TooltipBehavior(enable: false),
              legend: const Legend(isVisible: false),
              primaryXAxis: DateTimeAxis(
                title: AxisTitle(
                  text: 'Event date',
                  textStyle: context.appText.bodySmall,
                ),
                intervalType: DateTimeIntervalType.months,
                dateFormat: DateFormat.MMM(),
              ),
              primaryYAxis: NumericAxis(
                title: AxisTitle(
                  text: 'Hit %',
                  textStyle: context.appText.bodySmall,
                ),
                minimum: 0,
                maximum: 100,
                interval: 25,
              ),
              series: <CartesianSeries>[
                LineSeries<_ProgressPoint, DateTime>(
                  dataSource: points,
                  xValueMapper: (d, _) => d.date,
                  yValueMapper: (d, _) => d.pct,
                  animationDuration: 0,
                  markerSettings: const MarkerSettings(
                    isVisible: true,
                    shape: DataMarkerType.circle,
                    width: 5,
                    height: 5,
                  ),
                  color: context.appColors.primary,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressPoint {
  final DateTime date;
  final double pct;
  _ProgressPoint({required this.date, required this.pct});
}

class _EventAgg {
  _EventAgg({required this.date});
  DateTime date;
  double sumPct = 0;
  int rounds = 0;
}
