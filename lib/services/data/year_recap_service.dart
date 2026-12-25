import 'package:dgputt/models/game.dart';
import 'package:dgputt/models/game_identity.dart';
import 'package:dgputt/models/year_recap.dart';
import 'package:dgputt/services/data/totals_chart_helper.dart';

/// Reads a year's months, days and games out of the aggregated `_totalStats`
/// tree, for the pages of the yearly recap.
class YearRecapService {
  const YearRecapService();

  /// Putts a month or a year needs before its hit rate is worth comparing.
  static const int minPuttsForHitPct = 100;

  /// Putting days needed before a favorite weekday means anything.
  static const int minDaysForWeekday = 10;

  static const int maxBests = 4;

  /// Games where the lowest score is the best one, as in the functions'
  /// `statsGameRules.js`.
  static const Set<GameType> _lowestIsBest = {
    GameType.hundred,
    GameType.runsjo,
  };

  YearRecap build(Map<String, dynamic> totalUserData, DateTime start) {
    final node = yearNode(totalUserData, start) ?? const {};
    final months = [
      for (var month = 1; month <= 12; month++)
        monthNode(totalUserData, DateTime(start.year, month)) ?? const {},
    ];
    final days = _dayPutts(totalUserData, start.year);
    return YearRecap(
      monthPutts: [for (final month in months) _int(month['putts'])],
      dayPutts: days,
      longestStreak: _longestStreak(days.keys),
      rounds: _int(node['rounds']),
      games: _games(node),
      bests: _bests(totalUserData, start.year),
      hitPct: _hitPct(node, minPutts: 1),
      hitPctDelta: _hitPctDelta(
        node,
        yearNode(totalUserData, DateTime(start.year - 1)),
      ),
      bestHitMonth: _bestHitMonth(months),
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

  /// Taken between the rounded rates, so it always adds up with the ones
  /// shown.
  int? _hitPctDelta(
    Map<Object?, Object?> node,
    Map<Object?, Object?>? previous,
  ) {
    final now = _hitPct(node, minPutts: minPuttsForHitPct);
    final before = _hitPct(previous, minPutts: minPuttsForHitPct);
    if (now == null || before == null) return null;
    final delta = now.round() - before.round();
    return delta == 0 ? null : delta;
  }

  ({int month, double hitPct})? _bestHitMonth(
    List<Map<Object?, Object?>> months,
  ) {
    ({int month, double hitPct})? best;
    for (var i = 0; i < months.length; i++) {
      final hitPct = _hitPct(months[i], minPutts: minPuttsForHitPct);
      if (hitPct != null && hitPct > (best?.hitPct ?? 0)) {
        best = (month: i + 1, hitPct: hitPct);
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
