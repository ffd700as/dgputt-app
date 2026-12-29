import 'package:dgputt/models/hit_putt_data.dart';
import 'package:dgputt/models/station_variant.dart';
import 'package:dgputt/services/data/personal_best_service.dart';
import 'package:dgputt/services/league/stations/stations_stats_round.dart';
import 'package:dgputt/utils/stations_round_label.dart';

/// What a player's rounds of one setup add up to.
///
/// Rounds belong to a setup ([StationVariant.gameKeyFor]), not to the game it
/// was played as: change a game's rules and it starts afresh, change them back
/// and the earlier rounds are there again.
class OwnGameStats {
  const OwnGameStats._({
    required this.gameKey,
    required this.rounds,
    required this.unfinished,
    required this.average,
    required this.best,
    required this.bestPercent,
    required this.hitsPerDst,
    required this.puttsPerDst,
  });

  final String gameKey;

  final int rounds;

  /// Rounds without a result, such as a target not reached. They count in the
  /// putts and hits only.
  final int unfinished;

  /// Null before the first finished round.
  final double? average;
  final int? best;

  /// Putts made in the best round, in percent.
  final double? bestPercent;

  final List<int> hitsPerDst;
  final List<int> puttsPerDst;

  /// Adds up [rounds], stored rounds of [gameKey], leaving out those played
  /// before [since].
  factory OwnGameStats.of(
    String gameKey,
    Iterable<Map<Object?, Object?>> rounds, {
    DateTime? since,
  }) {
    int count = 0;
    final List<int> scores = [];
    final lowest = PersonalBestService.lowerIsBetter(gameKey);
    int? best;
    double? bestPercent;
    final List<int> hits = [];
    final List<int> putts = [];
    for (final round in rounds) {
      if (round['game'] != gameKey || round['isDeleted'] == true) continue;
      final played = DateTime.tryParse('${round['dateTime']}');
      if (since != null && (played == null || played.isBefore(since))) continue;
      count++;
      _add(hits, round['hitsPerDst']);
      _add(putts, round['puttsPerDst']);
      final tags = round['tags'];
      final incomplete =
          tags is List && tags.contains(StationsStatsRound.incompleteTag);
      final score = round['score'];
      if (incomplete || score is! num) continue;
      final value = score.toInt();
      scores.add(value);
      if (best == null || (lowest ? value < best : value > best)) {
        best = value;
        bestPercent = _percent(round['hits'], round['putts']);
      }
    }
    return OwnGameStats._(
      gameKey: gameKey,
      rounds: count,
      unfinished: count - scores.length,
      average: scores.isEmpty
          ? null
          : scores.reduce((a, b) => a + b) / scores.length,
      best: best,
      bestPercent: bestPercent,
      hitsPerDst: hits,
      puttsPerDst: putts,
    );
  }

  /// [rounds] of [gameKey] laid out like the player's stored statistics, all
  /// together and for the year and month of [date], for
  /// SessionHighlightService. Rounds kept out of the totals are not in the
  /// stored ones.
  static Map<String, Object?> asTotals(
    String gameKey,
    Iterable<Map<Object?, Object?>> rounds,
    DateTime date,
  ) {
    Map<String, Object?> node([DateTime? since]) {
      final stats = OwnGameStats.of(gameKey, rounds, since: since);
      final finished = stats.rounds - stats.unfinished;
      return {
        'statsPerGame': {
          gameKey: {
            'rounds': finished,
            'score': ((stats.average ?? 0) * finished).round(),
            'pb': ?stats.best,
          },
        },
      };
    }

    return {
      ...node(),
      '${date.year}': {
        ...node(DateTime(date.year)),
        '${date.month}': node(DateTime(date.year, date.month)),
      },
    };
  }

  static double? _percent(Object? hits, Object? putts) =>
      hits is num && putts is num && putts > 0 ? hits / putts * 100 : null;

  /// Putts made in all the rounds together, in percent.
  double? get averagePercent =>
      _percent(hitsPerDst.fold<int>(0, _sum), puttsPerDst.fold<int>(0, _sum));

  static int _sum(int a, int b) => a + b;

  static void _add(List<int> sums, Object? perDst) {
    if (perDst is! List) return;
    for (int i = 0; i < perDst.length; i++) {
      if (i == sums.length) sums.add(0);
      sums[i] += (perDst[i] as num?)?.toInt() ?? 0;
    }
  }

  ({String format, String value, String label}) _label(int score) =>
      stationsRoundLabel({'game': gameKey, 'score': score})!;

  /// What the results count: 'score', 'stations', 'time' or 'putts'.
  String get unit => _label(0).label;

  String get bestText => best == null ? '-' : _label(best!).value;

  String get averageText => switch (average) {
    null => '-',
    final value when unit == 'time' => _label(value.round()).value,
    final value => value.toStringAsFixed(1),
  };

  /// Putts and hits per distance in [dst], for the graph.
  List<HitPuttData> perDistance(List<String?> dst) => [
    for (int i = 0; i < dst.length; i++)
      HitPuttData(
        dst: dst[i] ?? '',
        putts: _at(puttsPerDst, i),
        hitPercentage: _at(puttsPerDst, i) == 0
            ? null
            : _at(hitsPerDst, i) / _at(puttsPerDst, i) * 100,
      ),
  ];

  static int _at(List<int> list, int i) => i < list.length ? list[i] : 0;
}
