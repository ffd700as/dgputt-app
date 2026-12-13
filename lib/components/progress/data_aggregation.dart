// Data aggregation helpers for dgputt stats.
// Each function is pure and testable-no direct Flutter or widget dependencies.

// import 'package:dgputt/components/progress/progress_utils.dart';

/// Aggregates stats for a game variant for a specific period (all/12m).
/// Returns a list of stats maps (one per variant), e.g.:
/// { 'variant': ..., 'avgScore': ..., 'rounds': ..., 'pb': ... }
List<Map<String, dynamic>> computeVariantStats({
  required Map<String, dynamic>? totalUserData,
  required String selectedGame,
  required List<String> variantSuffixes,
  required String selectedPeriod,
}) {
  final totals = <String, Map<String, num>>{};
  final pbMap = <String, num>{};
  final pbFinishedEarlyMap = <String, bool>{};
  final now = DateTime.now();

  // Iterate over each year entry
  final userData = Map<String, dynamic>.from(totalUserData ?? {});

  if (selectedPeriod == 'all') {
    // For All Time: only check statsPerGame at root (userData['statsPerGame'])
    if (userData.containsKey('statsPerGame')) {
      final rootStats = Map<String, dynamic>.from(userData['statsPerGame']);
      for (var suffix in variantSuffixes) {
        final key = '$selectedGame$suffix';
        if (rootStats.containsKey(key)) {
          final stats = rootStats[key] as Map;
          final score = toNum(stats['score']);
          final rounds = toNum(stats['rounds']).toInt();
          final putts = toNum(stats['putts']);
          totals.putIfAbsent(
            key,
            () => {'totalScore': 0, 'rounds': 0, 'totalPutts': 0},
          );
          totals[key]!['totalScore'] = totals[key]!['totalScore']! + score;
          totals[key]!['rounds'] = totals[key]!['rounds']! + rounds;
          totals[key]!['totalPutts'] = totals[key]!['totalPutts']! + putts;
          // Track pb if present
          if (stats.containsKey('pb')) {
            final pb = toNum(stats['pb']);
            if (!pbMap.containsKey(key) || pb > pbMap[key]!) {
              pbMap[key] = pb;
              pbFinishedEarlyMap[key] =
                  stats['pbFinishedEarly'] as bool? ?? false;
            }
          }
        }
      }
    }
    // For 12 months: iterate through years and months
  } else {
    bool isYearKey(String key) => key.length == 4 && int.tryParse(key) != null;
    bool isMonthKey(String key) => int.tryParse(key) != null;

    userData.entries.where((e) => isYearKey(e.key)).forEach((e) {
      final year = e.key;
      final yearMap = e.value as Map;
      // Monthly stats for '12m' period
      if (selectedPeriod == '12m') {
        yearMap.forEach((month, monthVal) {
          if (isMonthKey(month.toString()) &&
              monthVal is Map &&
              monthVal.containsKey('statsPerGame')) {
            // Check date threshold
            final yearInt = int.parse(year);
            final monthInt = int.parse(month);
            final date = DateTime(yearInt, monthInt);
            final threshold = DateTime(now.year, now.month - 11);
            if (date.isBefore(threshold)) return;
            final rawStats = Map<String, dynamic>.from(
              monthVal['statsPerGame'],
            );
            for (var suffix in variantSuffixes) {
              final key = '$selectedGame$suffix';
              if (rawStats.containsKey(key)) {
                final stats = rawStats[key] as Map;
                final score = toNum(stats['score']);
                final rounds = toNum(stats['rounds']).toInt();
                final putts = toNum(stats['putts']);
                totals.putIfAbsent(
                  key,
                  () => {'totalScore': 0, 'rounds': 0, 'totalPutts': 0},
                );
                totals[key]!['totalScore'] =
                    totals[key]!['totalScore']! + score;
                totals[key]!['rounds'] = totals[key]!['rounds']! + rounds;
                totals[key]!['totalPutts'] =
                    totals[key]!['totalPutts']! + putts;
                // Track pb if present (improved logic)
                if (stats.containsKey('pb')) {
                  final pb = toNum(stats['pb']);
                  final isLowestBest =
                      selectedGame == 'hundred' || selectedGame == 'runsjo';
                  if (!pbMap.containsKey(key)) {
                    pbMap[key] = pb;
                    pbFinishedEarlyMap[key] =
                        stats['pbFinishedEarly'] as bool? ?? false;
                  } else {
                    if (isLowestBest) {
                      if (pb < pbMap[key]!) {
                        pbMap[key] = pb;
                        pbFinishedEarlyMap[key] =
                            stats['pbFinishedEarly'] as bool? ?? false;
                      }
                    } else {
                      if (pb > pbMap[key]!) {
                        pbMap[key] = pb;
                        pbFinishedEarlyMap[key] =
                            stats['pbFinishedEarly'] as bool? ?? false;
                      }
                    }
                  }
                }
              }
            }
          }
        });
      }
    });
  }

  // Build the list of stats maps
  return totals.entries.map((entry) {
    final totalScore = entry.value['totalScore']!;
    final totalPutts = entry.value['totalPutts'] ?? 0;
    final rounds = entry.value['rounds']!.toInt();
    final avg = rounds > 0 ? totalScore / rounds : 0.0;
    final bool pbFinishedEarly = pbFinishedEarlyMap[entry.key] ?? false;
    return {
      'variant': entry.key,
      'avgScore': avg,
      'rounds': rounds,
      'pb': pbMap[entry.key] ?? 0,
      'totalScore': totalScore,
      'totalPutts': totalPutts,
      'pbFinishedEarly': pbFinishedEarly,
    };
  }).toList();
}

/// Safe num parser. Accepts int, double, String, returns num or 0.
num toNum(dynamic v) {
  if (v == null) return 0;
  if (v is num) return v;
  if (v is String) return num.tryParse(v) ?? 0;
  return 0;
}
