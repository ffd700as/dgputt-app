import 'dart:core';

// import 'dart:math';
import 'package:dgputt/models/hit_putt_data.dart';

/// Service that converts raw Firebase user–stats maps into a chart-ready
/// `List<HitPuttData>` based on
///   • game (e.g. “twenty”, “stormputt”)
///   • one or more variant indices
///   • time period (all-time, last 12 / 6 / 3 months)
class HitPuttDataService {
  /// Public entry-point used from the UI layer.
  static List<HitPuttData> buildHitPuttData({
    required String selectedGame,
    required List<String> variantSuffixes,
    required List<String?> dst,
    required dynamic totalUserData,
    required String period, // "all", "12m", "6m", "3m"
  }) {
    final userMap = _asMap(totalUserData);
    final int? monthsCount = period == '12m'
        ? 12
        : period == '6m'
        ? 6
        : period == '3m'
        ? 3
        : null;
    final statsSource = <String, Map<String, List<int>>>{};

    // Special case: aggregate ALL statsPerGame keys starting with prefix
    if (selectedGame == 'aim' || selectedGame == 'sevens') {
      final puttsAcc = List<int>.filled(dst.length, 0);
      final hitsAcc = List<int>.filled(dst.length, 0);

      void addFromEntry(Map<String, dynamic> entry) {
        final pList = entry['puttsPerDst'] as List<dynamic>? ?? [];
        final hList = entry['hitsPerDst'] as List<dynamic>? ?? [];
        for (var i = 0; i < dst.length; i++) {
          puttsAcc[i] += i < pList.length ? (pList[i] as num).toInt() : 0;
          hitsAcc[i] += i < hList.length ? (hList[i] as num).toInt() : 0;
        }
      }

      if (monthsCount == null) {
        final spg = _asMap(userMap['statsPerGame']);
        for (final k in spg.keys) {
          if (k.startsWith(selectedGame)) addFromEntry(_asMap(spg[k]));
        }
      } else {
        final now = DateTime.now();
        for (var m = 0; m < monthsCount; m++) {
          final dt = DateTime(now.year, now.month - m);
          final yearMap = _asMap(userMap[dt.year.toString()]);
          final monthMap = _asMap(yearMap[dt.month.toString()]);
          final spg = _asMap(monthMap['statsPerGame']);
          for (final k in spg.keys) {
            if (k.startsWith(selectedGame)) addFromEntry(_asMap(spg[k]));
          }
        }
      }
      return _toHitPuttList(puttsAcc, hitsAcc, dst);
    }

    void mergeSuffix(String suffix) {
      // When Cornhole is selected, include legacy Charlotte as the same family
      final List<String> gamePrefixes = selectedGame == 'cornhole'
          ? <String>['cornhole', 'charlotte']
          : <String>[selectedGame];

      // For Cornhole: group by full distance (digits after opponent digit). Opponent = first digit, distance = remaining 1–2 digits (0..11)
      String? distancePart;
      if (suffix.isNotEmpty) {
        // If suffix has at least 2 chars, use substring(1); otherwise treat it as distance-only
        distancePart = suffix.length >= 2 ? suffix.substring(1) : suffix;
      }
      final List<String> codes =
          (selectedGame == 'cornhole' &&
              distancePart != null &&
              distancePart.isNotEmpty)
          ? List<String>.generate(10, (i) => '$i$distancePart')
          : <String>[suffix];

      final puttsAcc = List<int>.filled(dst.length, 0);
      final hitsAcc = List<int>.filled(dst.length, 0);

      for (final prefix in gamePrefixes) {
        for (final code in codes) {
          final key = '$prefix$code';
          final arrays = (monthsCount == null)
              ? _aggregateAllTime(key, dst, userMap)
              : _aggregateOverMonths(key, monthsCount, dst, userMap);

          final p = arrays['putts']!;
          final h = arrays['hits']!;
          for (var i = 0; i < dst.length; i++) {
            if (i < p.length) puttsAcc[i] += p[i];
            if (i < h.length) hitsAcc[i] += h[i];
          }
        }
      }

      // Store under the *selected* key so downstream rendering remains unchanged
      final outKey = '$selectedGame$suffix';
      statsSource[outKey] = {'puttsPerDst': puttsAcc, 'hitsPerDst': hitsAcc};
    }

    for (var suffix in variantSuffixes) {
      mergeSuffix(suffix);
    }
    final puttsSum = List<int>.filled(dst.length, 0);
    final hitsSum = List<int>.filled(dst.length, 0);
    statsSource.forEach((_, arrays) {
      final p = arrays['puttsPerDst']!;
      final h = arrays['hitsPerDst']!;
      for (var i = 0; i < dst.length; i++) {
        puttsSum[i] += i < p.length ? p[i] : 0;
        hitsSum[i] += i < h.length ? h[i] : 0;
      }
    });
    return _toHitPuttList(puttsSum, hitsSum, dst);
  }

  /* ------------------------------------------------------------------------ */
  /*                              Helpers                                     */
  /* ------------------------------------------------------------------------ */

  static Map<String, List<int>> _aggregateAllTime(
    String key,
    List<String?> dst,
    Map<String, dynamic> userMap,
  ) {
    final putts = List<int>.filled(dst.length, 0);
    final hits = List<int>.filled(dst.length, 0);

    final entry = (key == 'All')
        ? userMap as Map? ?? {}
        : (userMap['statsPerGame'] as Map?)?[key] ?? {};

    final pList = entry['puttsPerDst'] as List<dynamic>? ?? [];
    final hList = entry['hitsPerDst'] as List<dynamic>? ?? [];
    for (var i = 0; i < dst.length; i++) {
      putts[i] = i < pList.length ? pList[i] as int : 0;
      hits[i] = i < hList.length ? hList[i] as int : 0;
    }
    return {'putts': putts, 'hits': hits};
  }

  static Map<String, List<int>> _aggregateOverMonths(
    String key,
    int monthsCount,
    List<String?> dst,
    Map<String, dynamic> userMap,
  ) {
    final now = DateTime.now();
    final putts = List<int>.filled(dst.length, 0);
    final hits = List<int>.filled(dst.length, 0);

    for (var m = 0; m < monthsCount; m++) {
      final dt = DateTime(now.year, now.month - m);
      final yearMap = _asMap(userMap[dt.year.toString()]);
      final monthMap = _asMap(yearMap[dt.month.toString()]);

      // Safely convert nested maps using _asMap
      final statsPerGame = _asMap(monthMap['statsPerGame']);

      final entryMap = key == 'All' ? monthMap : _asMap(statsPerGame[key]);

      // Nå kan vi hente listene uten å risikere null[key]
      final pList = entryMap['puttsPerDst'] as List<dynamic>? ?? [];
      final hList = entryMap['hitsPerDst'] as List<dynamic>? ?? [];

      for (var i = 0; i < dst.length; i++) {
        putts[i] += i < pList.length ? pList[i] as int : 0;
        hits[i] += i < hList.length ? hList[i] as int : 0;
      }
    }

    return {'putts': putts, 'hits': hits};
  }

  static List<HitPuttData> _toHitPuttList(
    List<int> putts,
    List<int> hits,
    List<String?> dst,
  ) {
    return List.generate(dst.length, (i) {
      final p = putts[i];
      final h = hits[i];
      final avg = p == 0 ? null : (h / p) * 100;
      return HitPuttData(putts: p, hitPercentage: avg, dst: dst[i] ?? '');
    });
  }

  static Map<String, dynamic> _asMap(dynamic raw) =>
      raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
}
