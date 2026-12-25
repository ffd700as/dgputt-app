import 'package:dgputt/models/recap.dart';
import 'package:dgputt/services/data/totals_chart_helper.dart';
import 'package:dgputt/services/data/year_recap_service.dart';
import 'package:dgputt/utils/custom_game_round.dart';
import 'package:dgputt/utils/stats_array.dart';

/// Builds a [Recap] from the aggregated `_totalStats` tree the progress
/// screens already read (`ProgressProvider.totalUserData`): a map of
/// `year -> month -> day` nodes each carrying `putts`, `hits`, `rounds`,
/// `hitsPerDst` and `puttsPerDst`.
///
/// One builder for every [RecapPeriod]: a period only decides which node is
/// recapped, what it is measured against and how much putting it takes.
class RecapService {
  const RecapService();

  /// A month is only worth recapping from this much putting - below it the
  /// numbers say nothing and the popup would be noise.
  static const int minMonthPutts = 100;
  static const int minMonthRounds = 2;

  /// A day is recapped from this many putts.
  static const int minDayPutts = 200;

  /// A year has to go above this many putts to be recapped.
  static const int yearPuttsToBeat = 500;

  /// A distance needs this many putts in the period before its hit rate is
  /// stable enough to show.
  static const int minPuttsPerDistance = 20;

  /// The same for a day, where [minPuttsPerDistance] could leave the table
  /// empty: 200 putts spread over every distance is 17 at each. A distance
  /// this thin is listed but never called improved.
  static const int minPuttsPerDistanceInDay = 10;

  /// The card fits six distance rows.
  static const int maxRows = 6;

  /// Percentage points a distance's hit rate must move from the rolling baseline
  /// before the row shows a comparison. Measured in points rather than as a
  /// fraction of the baseline so the bar is the same at every distance - four
  /// points off a 30% long putt is the same achievement as four off an 80%
  /// short one, where a relative test would demand nearly three times as much
  /// from the longer distance.
  static const double changeThreshold = 4;

  /// The recap for the [period] containing [date].
  ///
  /// Returns null when the period misses the volume gate, so callers can treat
  /// "no recap" as "show nothing".
  Recap? buildFor({
    required Map<String, dynamic>? totalUserData,
    required List<String> dst,
    required DateTime date,
    RecapPeriod period = RecapPeriod.month,
  }) {
    if (totalUserData == null || totalUserData.isEmpty) return null;
    final start = period.startOf(date);

    final node = _node(totalUserData, period, start);
    if (node == null) return null;

    return _recap(period, start, node, totalUserData, dst);
  }

  /// The recap for the day of [date], built from the player's own [rounds]
  /// (`_dgputt2/{uid}`, or any part of it that covers the day).
  ///
  /// Not read from [totalUserData] like the longer periods: that tree is
  /// updated by a Cloud Function some time after a round is stored, and this
  /// has to be right the moment a game ends. The tree only supplies what the
  /// day is measured against, so a day can be recapped without it.
  Recap? buildForDay({
    required Object? rounds,
    required Map<String, dynamic>? totalUserData,
    required List<String> dst,
    required DateTime date,
  }) {
    final start = RecapPeriod.day.startOf(date);
    final node = _dayFromRounds(rounds, start);
    return _recap(RecapPeriod.day, start, node, totalUserData ?? {}, dst);
  }

  /// The day node the Cloud Function will arrive at for [day] once it has
  /// caught up with [rounds].
  Map<Object?, Object?> _dayFromRounds(Object? rounds, DateTime day) {
    final played = <Map<Object?, Object?>>[
      if (rounds is Map)
        for (final round in rounds.values)
          if (round is Map &&
              round['isDeleted'] != true &&
              countsInTotals(round) &&
              _int(round['putts']) > 0 &&
              _isOn(round['dateTime'], day))
            round,
    ];
    return {
      'putts': played.fold<int>(0, (sum, r) => sum + _int(r['putts'])),
      'rounds': played.length,
      'hitsPerDst': _sum(played, 'hitsPerDst'),
      'puttsPerDst': _sum(played, 'puttsPerDst'),
    };
  }

  /// Whether a round's stored local [dateTime] falls on [day].
  bool _isOn(Object? dateTime, DateTime day) {
    final date = dateTime is String ? DateTime.tryParse(dateTime) : null;
    return date != null && RecapPeriod.day.startOf(date) == day;
  }

  Recap? _recap(
    RecapPeriod period,
    DateTime start,
    Map<Object?, Object?> node,
    Map<String, dynamic> totalUserData,
    List<String> dst,
  ) {
    final putts = _int(node['putts']);
    if (!_qualifies(period, putts, _int(node['rounds']))) return null;

    // A day is only measured against the months before it, by hit rate: how many
    // putts the day before happened to have says nothing about this one.
    final previous = period == RecapPeriod.day
        ? null
        : _node(totalUserData, period, period.before(start));
    final baseline = _baseline(totalUserData, period, start);
    final previousPutts = _int(previous?['putts']);
    final activity = _activity(period, node);
    final previousActivity = previous == null ? 0 : _activity(period, previous);

    return Recap(
      period: period,
      start: start,
      putts: putts,
      activity: activity,
      // Only report the comparison when the period actually beat the one before
      // it, and only against one that had putting in it - a delta measured off
      // a blank month says nothing about progress.
      puttsDelta: (previousPutts > 0 && putts > previousPutts)
          ? putts - previousPutts
          : null,
      activityDelta: (previousActivity > 0 && activity > previousActivity)
          ? activity - previousActivity
          : null,
      comparison: baseline.comparison,
      year: period == RecapPeriod.year
          ? const YearRecapService().build(totalUserData, start, dst)
          : null,
      rows: _rows(
        node,
        baseline.nodes,
        dst,
        minPutts: period == RecapPeriod.day
            ? minPuttsPerDistanceInDay
            : minPuttsPerDistance,
      ),
    );
  }

  bool _qualifies(RecapPeriod period, int putts, int rounds) =>
      switch (period) {
        RecapPeriod.day => putts >= minDayPutts,
        RecapPeriod.month => putts >= minMonthPutts && rounds >= minMonthRounds,
        RecapPeriod.year => putts > yearPuttsToBeat,
      };

  Map<Object?, Object?>? _node(
    Map<String, dynamic> totalUserData,
    RecapPeriod period,
    DateTime start,
  ) => switch (period) {
    RecapPeriod.day => dayNode(totalUserData, start),
    RecapPeriod.month => monthNode(totalUserData, start),
    RecapPeriod.year => yearNode(totalUserData, start),
  };

  /// The nodes hit rates are measured against - the same ones the progress
  /// charts compare with, so a distance the recap calls improved is improved by
  /// the chart's reckoning too: see [dayBaseline] for a day, the preceding
  /// months for a month, the year before for a year.
  ({Iterable<Map<Object?, Object?>> nodes, RecapComparison? comparison})
  _baseline(
    Map<String, dynamic> totalUserData,
    RecapPeriod period,
    DateTime start,
  ) {
    final (nodes, comparison) = switch (period) {
      RecapPeriod.day => switch (dayBaseline(totalUserData, start)) {
        (:final nodes, isThisMonth: true) => (nodes, RecapComparison.thisMonth),
        (:final nodes, isThisMonth: false) => (
          nodes,
          RecapComparison.previousMonths,
        ),
      },
      RecapPeriod.month => (
        previousMonthNodes(totalUserData, start),
        RecapComparison.previousMonths,
      ),
      RecapPeriod.year => (
        [?yearNode(totalUserData, period.before(start))],
        RecapComparison.previousYear,
      ),
    };
    return (nodes: nodes, comparison: nodes.isEmpty ? null : comparison);
  }

  /// See [Recap.activity].
  int _activity(RecapPeriod period, Map<Object?, Object?> node) =>
      switch (period) {
        RecapPeriod.day => _int(node['rounds']),
        RecapPeriod.month => _puttingDays(node),
        RecapPeriod.year => _numberedNodes(
          node,
        ).fold(0, (days, month) => days + _puttingDays(month)),
      };

  /// The distance rows: up to [maxRows] distances with enough putts, listed
  /// shortest first.
  ///
  /// Which distances make the cut is decided by [_selectionOrder], not by
  /// distance - but once chosen they're shown in distance order, which is how
  /// the table reads.
  List<RecapRow> _rows(
    Map<Object?, Object?> node,
    Iterable<Map<Object?, Object?>> baseline,
    List<String> dst, {
    required int minPutts,
  }) {
    final hits = statsArray(node['hitsPerDst']);
    final putts = statsArray(node['puttsPerDst']);
    final baselineHits = _sum(baseline, 'hitsPerDst');
    final baselinePutts = _sum(baseline, 'puttsPerDst');

    final indices = _selectionOrder(
      dst.length < putts.length ? dst.length : putts.length,
    ).where((i) => putts[i] >= minPutts).take(maxRows).toList()..sort();

    return [
      for (final i in indices)
        () {
          final hitPct = i < hits.length ? hits[i] / putts[i] * 100 : 0.0;
          final previousHitPct = _baselineHitPct(
            i < baselineHits.length ? baselineHits[i] : 0,
            i < baselinePutts.length ? baselinePutts[i] : 0,
          );
          return RecapRow(
            distance: dst[i],
            putts: putts[i],
            hitPct: hitPct,
            previousHitPct: previousHitPct,
            hitPctDelta: _hitPctChange(hitPct, putts[i], previousHitPct),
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

  /// Percentage points between [hitPct] and the baseline hit rate, when the
  /// change clears [changeThreshold] either way.
  double? _hitPctChange(double hitPct, int putts, double? previous) {
    if (putts < minPuttsPerDistance || previous == null) return null;
    final change = hitPct - previous;
    return change.abs() > changeThreshold ? change : null;
  }

  double? _baselineHitPct(int hits, int putts) =>
      putts < minPuttsPerDistance ? null : hits / putts * 100;

  /// Element-wise sum of [type] across [nodes].
  List<int> _sum(Iterable<Map<Object?, Object?>> nodes, String type) {
    final total = <int>[];
    for (final node in nodes) {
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

  /// Days in a month's [node] with at least one putt.
  int _puttingDays(Map<Object?, Object?> node) =>
      _numberedNodes(node).where((day) => _int(day['putts']) > 0).length;

  /// The day nodes of a month, or the month nodes of a year. They sit alongside
  /// the node's own totals under numeric keys.
  Iterable<Map<Object?, Object?>> _numberedNodes(
    Map<Object?, Object?> node,
  ) sync* {
    for (final entry in node.entries) {
      final value = entry.value;
      if (int.tryParse('${entry.key}') != null && value is Map) yield value;
    }
  }

  static int _int(dynamic value) => value is num ? value.toInt() : 0;
}
