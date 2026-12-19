import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:material_ui/material_ui.dart';
//import 'package:syncfusion_flutter_charts/charts.dart';
import 'package:dgputt/components/progress/progress_over_time_graph.dart';
import 'package:dgputt/design_system/app_text.dart';

class ProgressOverTimeGraph extends StatelessWidget {
  // Utility to safely cast any value to double
  num? toDoubleSafe(dynamic v) {
    if (v == null) return null;
    if (v is int) return v.toDouble();
    if (v is double) return v;
    return double.tryParse(v.toString());
  }

  final dynamic totalUserData;
  final String selectedGame;
  final String variantKey;
  final String selectedPeriod;
  final Color color;
  final Map<String, String> variantLabels;

  const ProgressOverTimeGraph({
    super.key,
    required this.totalUserData,
    required this.selectedGame,
    required this.variantKey,
    required this.selectedPeriod,
    required this.color,
    required this.variantLabels,
  });

  @override
  Widget build(BuildContext context) {
    final userData = Map<String, dynamic>.from(totalUserData as Map);

    // Build list of the last 12 months (oldest to newest)
    final now = DateTime.now();
    final monthsList = List.generate(
      12,
      (i) => DateTime(now.year, now.month - 11 + i, 1),
    );
    // Maps: 1 = current month, 12 = 12 months ago
    final Map<int, int?> puttsPerMonth = {};
    final Map<int, double?> scorePerMonth = {};
    final Map<int, int?> pbPerMonth = {};

    for (int i = 0; i < 12; i++) {
      final dt = monthsList[i];
      final yearStr = dt.year.toString();
      final monthStr = dt.month.toString();
      final key = i + 1;
      final yearVal = userData[yearStr];
      final monthVal = (yearVal is Map) ? yearVal[monthStr] : null;
      final stats = (monthVal is Map && monthVal.containsKey('statsPerGame'))
          ? Map<String, dynamic>.from(monthVal['statsPerGame'])
          : null;
      final v = (stats != null) ? stats[variantKey] : null;
      if (v == null) continue;

      // Putts
      puttsPerMonth[key] = _parseInt(v['putts']);

      // Score (as avg, skip if rounds missing)
      final scoreInt = _parseInt(v['score']);
      final roundsInt = _parseInt(v['rounds']);
      scorePerMonth[key] = (roundsInt != null && roundsInt > 0)
          ? scoreInt! / roundsInt
          : null; // null for missing/zero rounds

      // PB
      final pb = _parseInt(v['pb']);
      if (pb != null && pb > 0) {
        pbPerMonth[key] = (pbPerMonth[key] == null || pb < pbPerMonth[key]!)
            ? pb
            : pbPerMonth[key];
      }
    }

    // Prepare monthly data for chart: always keys 1..12, fill missing with null for score/pb
    final List<Map<String, dynamic>> monthlyData = List.generate(12, (i) {
      final key = i + 1;
      return {
        'monthKey': key,
        'putts': puttsPerMonth[key] ?? 0,
        'score': scorePerMonth.containsKey(key) ? scorePerMonth[key] : null,
        'pb': pbPerMonth.containsKey(key) ? pbPerMonth[key] : null,
        'date': monthsList[i],
        'dateCategory':
            "${monthsList[i].year}-${monthsList[i].month.toString().padLeft(2, '0')}",
      };
    });

    // Filter on period: 1-3 for 3m, 1-6 for 6m, 1-12 for 12m/all
    int monthsBack = selectedPeriod == '3m'
        ? 3
        : selectedPeriod == '6m'
        ? 6
        : 12;
    final periodMonthlyData = monthlyData.sublist(
      monthlyData.length - monthsBack,
    );

    // Aggregate annual putts all years
    final List<Map<String, dynamic>> annualData = [];
    bool isYearKey(String key) => key.length == 4 && int.tryParse(key) != null;
    userData.entries.where((e) => isYearKey(e.key)).forEach((e) {
      final yearKey = e.key;
      final yearVal = e.value;
      if (yearVal is String) {
        // Fallback: yearVal holds total putts as a string
        annualData.add({
          'label': yearKey,
          'putts': int.tryParse(yearVal) ?? 0,
          'score': null,
          'pb': null,
          'date': DateTime(int.parse(yearKey), 1, 1),
          'dateCategory': yearKey,
        });
      } else if (yearVal is Map) {
        if (yearVal.containsKey('statsPerGame')) {
          final rawStats = Map<String, dynamic>.from(yearVal['statsPerGame']);
          final v = rawStats[variantKey];
          if (v != null) {
            // Putts
            final p = v['putts'];
            int putts = 0;
            if (p is String) {
              putts = int.tryParse(p) ?? 0;
            } else if (p is int) {
              putts = p;
            }
            // Score and rounds
            final s = v['score'];
            final r = v['rounds'];
            int scoreInt = 0;
            int roundsInt = 0;
            if (s is String) {
              scoreInt = int.tryParse(s) ?? 0;
            } else if (s is int) {
              scoreInt = s;
            }
            if (r is String) {
              roundsInt = int.tryParse(r) ?? 0;
            } else if (r is int) {
              roundsInt = r;
            }
            final avgScore = roundsInt > 0 ? scoreInt / roundsInt : null;
            // PB
            final pbValue = v['pb'];
            int? pb;
            if (pbValue is String) {
              final parsedPb = int.tryParse(pbValue);
              if (parsedPb != null && parsedPb > 0) {
                pb = parsedPb;
              }
            } else if (pbValue is int) {
              if (pbValue > 0) {
                pb = pbValue;
              }
            }
            annualData.add({
              'label': yearKey,
              'putts': putts,
              'score': avgScore,
              'pb': pb,
              'date': DateTime(int.parse(yearKey), 1, 1),
              'dateCategory': yearKey,
            });
          }
        }
      }
    });

    // Sort annualData by year if showing all
    if (selectedPeriod == 'all') {
      annualData.sort(
        (a, b) => int.parse(a['label']).compareTo(int.parse(b['label'])),
      );
    }
    // dataSource: for selectedPeriod != 'all', use periodMonthlyData
    final dataSource = selectedPeriod == 'all' ? annualData : periodMonthlyData;
    final monthLetterLabel = selectedPeriod == 'all' ? false : true;
    final lines = [
      LineSeriesSpec(
        yKey: 'score',
        name: 'Avg Score',
        color: context.appColors.gameFroysa,
      ),
      LineSeriesSpec(
        color: context.appColors.gameRunsjo,
        yKey: 'pb',
        name: 'PB',
      ),
    ];

    return Column(
      children: [
        AppText.body(
          'Progress over time (${variantLabels[variantKey] ?? variantKey})',
          fontWeight: FontWeight.bold,
        ),
        SimpleProgressGraph(
          dataSource: dataSource,
          xKey: 'dateCategory',
          columnYKey: 'putts',
          columnColor: color,
          columnName: 'Putts',
          lines: lines,
          monthLetterLabel: monthLetterLabel,
        ),
      ],
    );
  }
}

// Helper function to parse ints safely
int? _parseInt(dynamic v) {
  if (v is int) return v;
  if (v is String) return int.tryParse(v);
  return null;
}
