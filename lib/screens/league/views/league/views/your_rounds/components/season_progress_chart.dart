import 'package:dgputt/components/progress/progress_over_time_graph.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/screens/league/views/league/views/your_rounds/components/chart_thresholds.dart';
import 'package:dgputt/services/league/league_stats_totals_service.dart';
import 'package:dgputt/services/league/season_putts_service.dart';
import 'package:material_ui/material_ui.dart';

/// Putts, C1 core, C1 edge and C1X from season to season, in the chart the
/// Progress tab uses for months and years.
class SeasonProgressChart extends StatelessWidget {
  const SeasonProgressChart({super.key, required this.seasons});

  /// Oldest first.
  final List<SeasonPutts> seasons;

  /// Whether there is a change from one season to another to show.
  static bool hasEnough(List<SeasonPutts> seasons) =>
      seasons.where((s) => s.putts.putts > 0).length >=
      ChartThresholds.progressSeasons;

  static final Map<String, double? Function(PuttTotals)> _scores = {
    'C1 Core': (p) => p.c1Core,
    'C1 Edge': (p) => p.c1Edge,
    'C1X': (p) => p.c1x,
  };

  /// What the chart draws. A score is null, and left out, in a season with
  /// too few putts to say something.
  static List<Map<String, dynamic>> dataOf(List<SeasonPutts> seasons) => [
    for (final SeasonPutts s in seasons)
      {
        'season': shortTitle(s.season.title),
        'putts': s.putts.putts,
        for (final MapEntry(:key, :value) in _scores.entries)
          key: _hasEnoughPutts(s.putts) ? _fraction(value(s.putts)) : null,
      },
  ];

  /// "2026/2027" as "26/27" on two lines: in full, five of them don't fit side
  /// by side.
  static String shortTitle(String title) => title.replaceFirstMapped(
    RegExp(r'^\d\d(\d\d)/\d\d(\d\d)$'),
    (m) => '${m[1]}/\n${m[2]}',
  );

  static bool _hasEnoughPutts(PuttTotals putts) =>
      putts.puttsPerDst.fold(0, (a, b) => a + b) >=
      ChartThresholds.distancePutts;

  static double? _fraction(double? percent) =>
      percent == null ? null : percent / 100;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final List<Map<String, dynamic>> data = dataOf(seasons);
    final Map<String, Color> lineColors = {
      'C1 Core': colors.secondary,
      'C1 Edge': colors.gameSurvival,
      'C1X': colors.success,
    };

    return Semantics(
      label: _summary(data),
      child: SimpleProgressGraph(
        dataSource: data,
        xKey: 'season',
        columnYKey: 'putts',
        columnColor: colors.secondary,
        lines: [
          for (final MapEntry(key: name, value: color) in lineColors.entries)
            // One season alone shows no development.
            if (data.where((d) => d[name] != null).length >=
                ChartThresholds.progressSeasons)
              LineSeriesSpec(yKey: name, color: color, name: name),
        ],
      ),
    );
  }

  /// The chart in words, for screen readers.
  String _summary(List<Map<String, dynamic>> data) => [
    for (final (int i, Map<String, dynamic> d) in data.indexed)
      [
        '${seasons[i].season.title}: ${d['putts']} putts',
        for (final String name in _scores.keys)
          if (d[name] case final double value)
            '$name ${(value * 100).round()}%',
      ].join(', '),
  ].join('. ');
}
