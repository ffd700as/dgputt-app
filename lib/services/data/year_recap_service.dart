import 'package:dgputt/models/game.dart';
import 'package:dgputt/models/game_identity.dart';
import 'package:dgputt/models/year_recap.dart';
import 'package:dgputt/services/data/totals_chart_helper.dart';
import 'package:dgputt/utils/futures.dart';
import 'package:dgputt/utils/stats_array.dart';

/// Reads a year's months, days and games out of the aggregated `_totalStats`
/// tree, for the pages of the yearly recap.
class YearRecapService {
  const YearRecapService();

  /// Putts a month or a year needs before its hit rate is worth comparing.
  static const int minPuttsForHitPct = 100;

  /// Putts needed from each distance a C1 score is made of. Every distance
  /// weighs the same in it, so a handful from one of them could decide it.
  static const int minPuttsPerC1Distance = 20;

  /// Putting days needed before a favorite weekday means anything.
  static const int minDaysForWeekday = 10;

  static const int maxBests = 4;

  /// Games where the lowest score is the best one, as in the functions'
  /// `statsGameRules.js`.
  static const Set<GameType> _lowestIsBest = {
    GameType.hundred,
    GameType.runsjo,
  };

  /// [dst] are the distance labels in the player's unit.
  YearRecap build(
    Map<String, dynamic> totalUserData,
    DateTime start,
    List<String> dst,
  ) {
    final node = yearNode(totalUserData, start) ?? const {};
    final months = [
      for (var month = 1; month <= 12; month++)
        monthNode(totalUserData, DateTime(start.year, month)) ?? const {},
    ];
    final days = _dayPutts(totalUserData, start.year);
    final previous = yearNode(totalUserData, DateTime(start.year - 1));
    final c1 = _C1.of(node);
    final previousC1 = _C1.of(previous);
    return YearRecap(
      monthPutts: [for (final month in months) _int(month['putts'])],
      dayPutts: days,
      longestStreak: _longestStreak(days.keys),
      rounds: _int(node['rounds']),
      games: _games(node),
      bests: _bests(totalUserData, start.year),
      hitPct: _hitPct(node, minPutts: 1),
      hitPctDelta: _change(
        _hitPct(node, minPutts: minPuttsForHitPct),
        _hitPct(previous, minPutts: minPuttsForHitPct),
      ),
      c1x: _score(c1.c1x, previousC1.c1x),
      c1Core: _score(c1.core, previousC1.core),
      c1Edge: _score(c1.edge, previousC1.edge),
      ninetyPctDistance: _ninetyPctDistance(
        c1,
        previousC1,
        isFeet: dst.contains('16ft'),
      ),
      bestMonth: _bestMonth(months),
      favoriteWeekday: _favoriteWeekday(days.keys),
    );
  }

  Map<DateTime, int> _dayPutts(Map<String, dynamic> totals, int year) {
    final putts = <DateTime, int>{};
    for (
      var day = DateTime(year);
      day.year == year;
      day = DateTime(year, day.month, day.day + 1)
    ) {
      final count = _int(dayNode(totals, day)?['putts']);
      if (count > 0) putts[day] = count;
    }
    return putts;
  }

  /// [days] in ascending order.
  int _longestStreak(Iterable<DateTime> days) {
    var longest = 0;
    var current = 0;
    DateTime? expected;
    for (final day in days) {
      current = day == expected ? current + 1 : 1;
      if (current > longest) longest = current;
      expected = DateTime(day.year, day.month, day.day + 1);
    }
    return longest;
  }

  int? _favoriteWeekday(Iterable<DateTime> days) {
    if (days.length < minDaysForWeekday) return null;
    final counts = List.filled(DateTime.daysPerWeek, 0);
    for (final day in days) {
      counts[day.weekday - 1]++;
    }
    final most = counts.reduce((a, b) => a > b ? a : b);
    if (counts.where((count) => count == most).length > 1) return null;
    return counts.indexOf(most) + 1;
  }

  double? _hitPct(Map<Object?, Object?>? node, {required int minPutts}) {
    final putts = _int(node?['putts']);
    return putts < minPutts ? null : _int(node?['hits']) / putts * 100;
  }

  /// The change between two rates. Taken between the rounded ones, so it always
  /// adds up with those shown.
  int? _change(double? now, double? before) {
    if (now == null || before == null) return null;
    final delta = now.round() - before.round();
    return delta == 0 ? null : delta;
  }

  YearRecapScore? _score(double? now, double? before) =>
      now == null ? null : YearRecapScore(now, delta: _change(now, before));

  YearRecapDistance? _ninetyPctDistance(
    _C1 c1,
    _C1 previous, {
    required bool isFeet,
  }) {
    final now = c1.ninetyPctDistance(isFeet: isFeet);
    if (now == null) return null;
    final before = previous.ninetyPctDistance(isFeet: isFeet);
    final delta = before == null ? 0.0 : now - before;
    return YearRecapDistance(
      now,
      isFeet: isFeet,
      delta: delta == 0 ? null : delta,
    );
  }

  ({int month, double pct, bool isC1x})? _bestMonth(
    List<Map<Object?, Object?>> months,
  ) {
    final c1x = [for (final month in months) _C1.of(month).c1x];
    final isC1x = c1x.nonNulls.length > 1;
    final rates = isC1x
        ? c1x
        : [
            for (final month in months)
              _hitPct(month, minPutts: minPuttsForHitPct),
          ];
    ({int month, double pct, bool isC1x})? best;
    for (final (i, pct) in rates.indexed) {
      if (pct != null && pct > (best?.pct ?? 0)) {
        best = (month: i + 1, pct: pct, isC1x: isC1x);
      }
    }
    return best;
  }

  List<YearRecapGame> _games(Map<Object?, Object?> node) {
    final rounds = <GameIdentity, int>{};
    for (final MapEntry(:key, :value) in _statsPerGame(node).entries) {
      final game = GameIdentity.forKey(key);
      final count = _int(value['rounds']);
      if (game == null || count <= 0) continue;
      rounds[game] = (rounds[game] ?? 0) + count;
    }
    return [
      for (final MapEntry(:key, :value) in rounds.entries)
        YearRecapGame(game: key, rounds: value),
    ]..sort((a, b) => b.rounds.compareTo(a.rounds));
  }

  /// The scores that beat every earlier year's, or simply the best ones when
  /// this is the first year there is anything from.
  List<YearRecapBest> _bests(Map<String, dynamic> totals, int year) {
    final earlier = [
      for (final MapEntry(:key, :value) in totals.entries)
        if (value is Map && (int.tryParse(key) ?? year) < year)
          _statsPerGame(value),
    ];
    final isFirstYear = earlier.every((stats) => stats.isEmpty);

    final bests = <({YearRecapBest best, int rounds})>[];
    final stats = _statsPerGame(yearNode(totals, DateTime(year)) ?? const {})
        .entries;
    for (final MapEntry(:key, :value) in stats) {
      final game = GameIdentity.forKey(key);
      // A cornhole score only means something next to the opponent's.
      if (game == null || game.type == GameType.cornhole) continue;
      final score = _int(value['pb']);
      if (score <= 0) continue;

      final lowest = _lowestIsBest.contains(game.type);
      int? previous;
      for (final year in earlier) {
        final pb = _int(year[key]?['pb']);
        if (pb <= 0) continue;
        if (previous == null || (lowest ? pb < previous : pb > previous)) {
          previous = pb;
        }
      }
      final beaten =
          previous != null && (lowest ? score < previous : score > previous);
      if (!beaten && !isFirstYear) continue;

      bests.add((
        best: YearRecapBest(
          game: game,
          setup: key.toLowerCase().startsWith(game.key)
              ? key.substring(game.key.length)
              : '',
          score: score,
          previous: previous,
        ),
        rounds: _int(value['rounds']),
      ));
    }
    bests.sort((a, b) => b.rounds.compareTo(a.rounds));
    return [for (final (:best, rounds: _) in bests.take(maxBests)) best];
  }

  Map<String, Map<Object?, Object?>> _statsPerGame(Map<Object?, Object?> node) {
    final stats = node['statsPerGame'];
    return {
      if (stats is Map)
        for (final MapEntry(:key, :value) in stats.entries)
          if (value is Map) '$key': value,
    };
  }

  static int _int(Object? value) => value is num ? value.toInt() : 0;
}

/// The C1 figures of one node, by the Progress tab's own formulas, but only
/// where there are enough putts behind them.
class _C1 {
  const _C1(this._hits, this._putts);

  factory _C1.of(Map<Object?, Object?>? node) {
    final hits = statsIntList(node?['hitsPerDst']);
    final putts = statsIntList(node?['puttsPerDst']);
    // A distance with few putts counts as one with none.
    for (var i = 0; i < putts.length; i++) {
      if (putts[i] >= YearRecapService.minPuttsPerC1Distance) continue;
      hits[i] = 0;
      putts[i] = 0;
    }
    return _C1(hits, putts);
  }

  final List<int> _hits;
  final List<int> _putts;

  // Indices 1-3 are 5-7 m, and 4-6 are 8-10 m. C1X does without 4 m.
  bool get _hasCore => _putts.getRange(1, 4).every((putts) => putts > 0);
  bool get _hasEdge => _putts.getRange(4, 7).every((putts) => putts > 0);

  double? get core => _hasCore ? c1CoreScore(_hits, _putts) : null;
  double? get edge => _hasEdge ? c1EdgeScore(_hits, _putts) : null;
  double? get c1x => _hasCore && _hasEdge ? c1xScore(_hits, _putts) : null;

  /// Rounded as it is shown: to a tenth of a meter, or a whole foot.
  double? ninetyPctDistance({required bool isFeet}) {
    if (!_hasCore) return null;
    final distance = nineteePercentDst(_hits, _putts, isFeet);
    if (distance <= 0) return null;
    return isFeet
        ? distance.roundToDouble()
        : (distance * 10).roundToDouble() / 10;
  }
}
