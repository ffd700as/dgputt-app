import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/providers/league/active_league/your_rounds_provider.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:syncfusion_flutter_charts/charts.dart';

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

    final List<ProgressPoint> points = progressPoints(rounds);
    if (points.isEmpty) return const SizedBox.shrink();
    // New years between the first event and the last.
    final int years = points.last.date.year - points.first.date.year;
    final List<List<ProgressPoint>> lines = provider.showsAllSeasons
        ? progressPerSeason(points)
        : [points];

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
                // Over several years a mark at each new year; months would
                // land on a random few.
                intervalType: years > 1
                    ? DateTimeIntervalType.years
                    : DateTimeIntervalType.months,
                interval: years > 1 ? (years / 6).ceilToDouble() : null,
                dateFormat: switch (years) {
                  0 => DateFormat.MMM(),
                  // On its own line: "Oct 25" would read as a day.
                  1 => DateFormat('MMM\nyyyy'),
                  _ => DateFormat.y(),
                },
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
                for (final List<ProgressPoint> line in lines)
                  LineSeries<ProgressPoint, DateTime>(
                    dataSource: line,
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

class ProgressPoint {
  const ProgressPoint({required this.date, required this.pct, this.seasonId});

  final DateTime date;
  final double pct;
  final String? seasonId;
}

/// One point per event in [rounds], oldest first.
List<ProgressPoint> progressPoints(List<Map<String, dynamic>> rounds) {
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
    final evAgg = agg.putIfAbsent(
      eventId,
      () => _EventAgg(date: dt, seasonId: r['seasonId'] as String?),
    );
    evAgg.date = dt;
    evAgg.sumPct += (hits / putts) * 100.0;
    evAgg.rounds += 1;
  }

  return agg.values
      .map(
        (a) => ProgressPoint(
          date: a.date,
          seasonId: a.seasonId,
          pct: a.rounds > 0 ? a.sumPct / a.rounds : 0,
        ),
      )
      .toList()
    ..sort((a, b) => a.date.compareTo(b.date));
}

/// [points] split into one line per season, so none is drawn across the break
/// between two. Expects them oldest first.
///
/// Events without a season form a line of their own, broken where a season
/// comes in between.
List<List<ProgressPoint>> progressPerSeason(List<ProgressPoint> points) {
  final Map<(String?, String?), List<ProgressPoint>> lines = {};
  String? latest;
  for (final ProgressPoint p in points) {
    final String? season = (p.seasonId ?? '').isEmpty ? null : p.seasonId;
    latest = season ?? latest;
    lines
        .putIfAbsent((season, season == null ? latest : null), () => [])
        .add(p);
  }
  return lines.values.toList();
}

class _EventAgg {
  _EventAgg({required this.date, this.seasonId});
  DateTime date;
  final String? seasonId;
  double sumPct = 0;
  int rounds = 0;
}
