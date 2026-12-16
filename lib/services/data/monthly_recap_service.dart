import 'package:dgputt/models/monthly_recap.dart';
import 'package:dgputt/services/data/totals_chart_helper.dart';
import 'package:dgputt/utils/stats_array.dart';

/// Builds a [MonthlyRecap] from the aggregated `_totalStats` tree the progress
/// screens already read (`ProgressProvider.totalUserData`): a map of
/// `year -> month -> day` nodes each carrying `putts`, `hits`, `rounds`,
/// `hitsPerDst` and `puttsPerDst`.
///
/// Built for a period rather than hard-wired to a month: [buildFor] takes the
/// month to recap, so a daily or yearly variant only needs a different window
/// helper, not a different service.
class MonthlyRecapService {
  const MonthlyRecapService();

  /// A month is only worth recapping above this much putting - below it the
  /// numbers say nothing and the popup would be noise.
  static const int minPutts = 100;
  static const int minRounds = 2;

  /// A distance needs this many putts in the month before its hit rate is
  /// stable enough to show.
  static const int minPuttsPerDistance = 20;

  /// The card fits six distance rows.
  static const int maxRows = 6;

  /// Percentage points a distance's hit rate must gain on the rolling baseline
  /// before the row shows a comparison. Measured in points rather than as a
  /// fraction of the baseline so the bar is the same at every distance - four
  /// points off a 30% long putt is the same achievement as four off an 80%
  /// short one, where a relative test would demand nearly three times as much
  /// from the longer distance.
  static const double improvementThreshold = 4;

  /// The recap for the month containing [date] - the month that just ended when
  /// called on the first open of a new month.
  ///
  /// Returns null when the month misses the volume gate, so callers can treat
  /// "no recap" as "show nothing".
  MonthlyRecap? buildFor({
    required Map<String, dynamic>? totalUserData,
    required List<String> dst,
    required DateTime date,
  }) {
    if (totalUserData == null || totalUserData.isEmpty) return null;
    final month = DateTime(date.year, date.month);

    final node = monthNode(totalUserData, month);
    if (node == null) return null;

    final putts = _int(node['putts']);
    final rounds = _int(node['rounds']);
    if (putts < minPutts || rounds < minRounds) return null;

    final previous = monthNode(
      totalUserData,
      DateTime(month.year, month.month - 1),
    );
    final previousPutts = _int(previous?['putts']);
    final days = _puttingDays(node);
    final previousDays = previous == null ? 0 : _puttingDays(previous);

    return MonthlyRecap(
      month: month,
      putts: putts,
      days: days,
      // Only report the comparison when the month actually beat the one before
      // it, and only against a month that had putting in it - a delta measured
      // off a blank month says nothing about progress.
      puttsDelta: (previousPutts > 0 && putts > previousPutts)
          ? putts - previousPutts
          : null,
      daysDelta: (previousDays > 0 && days > previousDays)
          ? days - previousDays
          : null,
      rows: _rows(totalUserData, node, month, dst),
    );
  }

  /// The distance rows: up to [maxRows] distances with enough putts, listed
  /// shortest first.
  ///
  /// Which distances make the cut is decided by [_selectionOrder], not by
  /// distance - but once chosen they're shown in distance order, which is how
  /// the table reads.
  List<MonthlyRecapRow> _rows(
    Map<String, dynamic> totalUserData,
    Map<Object?, Object?> node,
    DateTime month,
    List<String> dst,
  ) {
    final hits = statsArray(node['hitsPerDst']);
    final putts = statsArray(node['puttsPerDst']);
    final baselineHits = _windowSum(totalUserData, month, 'hitsPerDst');
    final baselinePutts = _windowSum(totalUserData, month, 'puttsPerDst');

    final indices =
        _selectionOrder(dst.length < putts.length ? dst.length : putts.length)
            .where((i) => putts[i] >= minPuttsPerDistance)
            .take(maxRows)
            .toList()
          ..sort();

    return [
      for (final i in indices)
        () {
          final hitPct = i < hits.length ? hits[i] / putts[i] * 100 : 0.0;
          return MonthlyRecapRow(
            distance: dst[i],
            putts: putts[i],
            hitPct: hitPct,
            hitPctDelta: _hitPctGain(
              hitPct,
              i < baselineHits.length ? baselineHits[i] : 0,
              i < baselinePutts.length ? baselinePutts[i] : 0,
            ),
          );
        }(),
    ];
  }

  /// The order distances are considered for a place in the table, over the
  /// first [length] entries of the practice range.
  ///
  /// The core of the range comes first - 5–10m, or 16–33ft - because that's
  /// where practice happens and where the table earns its space. Only when the
  /// core can't fill six rows does the tap-in end (4m / 13ft) get pulled in,
  /// and after that the circle 2 distances in ascending order.
  ///
  /// Index-based rather than distance-based so it holds for metres and feet
  /// alike: both lists put the shortest distance at 0, the core at 1–6 and
  /// circle 2 from 7 up.
  Iterable<int> _selectionOrder(int length) sync* {
    for (var i = _coreStart; i <= _coreEnd && i < length; i++) {
      yield i;
    }
    if (length > _shortestIndex) yield _shortestIndex;
    for (var i = _coreEnd + 1; i < length; i++) {
      yield i;
    }
  }

  /// The tap-in end of the practice range (4m / 13ft).
  static const int _shortestIndex = 0;

  /// The core practice range (5–10m / 16–33ft), inclusive.
  static const int _coreStart = 1;
  static const int _coreEnd = 6;

  /// Percentage points gained on the rolling baseline hit rate, when the gain
  /// clears [improvementThreshold].
  double? _hitPctGain(double hitPct, int windowHits, int windowPutts) {
    if (windowPutts < minPuttsPerDistance) return null;
    final gain = hitPct - windowHits / windowPutts * 100;
    return gain > improvementThreshold ? gain : null;
  }

  /// Element-wise sum of [type] across the rolling baseline window - the same
  /// months the progress charts compare against, so a distance the recap calls
  /// improved is improved by the chart's reckoning too.
  List<int> _windowSum(
    Map<String, dynamic> totalUserData,
    DateTime month,
    String type,
  ) {
    final total = <int>[];
    for (final node in previousMonthNodes(totalUserData, month)) {
      final values = statsArray(node[type]);
      for (var i = 0; i < values.length; i++) {
        if (i < total.length) {
          total[i] += values[i];
        } else {
          total.add(values[i]);
        }
      }
    }
    return total;
  }

  /// Days in [node] with at least one putt. Day nodes sit alongside the month's
  /// own totals under numeric keys.
  int _puttingDays(Map<Object?, Object?> node) {
    var days = 0;
    for (final entry in node.entries) {
      if (int.tryParse('${entry.key}') == null) continue;
      final day = entry.value;
      if (day is Map && _int(day['putts']) > 0) days++;
    }
    return days;
  }

  static int _int(dynamic value) => value is num ? value.toInt() : 0;
}
