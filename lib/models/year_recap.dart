import 'package:dgputt/models/game_identity.dart';

/// What a yearly recap tells beyond the numbers every recap has: the year's
/// months, days and games. Built by `YearRecapService`, carried by
/// `Recap.year`.
class YearRecap {
  const YearRecap({
    required this.monthPutts,
    required this.dayPutts,
    required this.longestStreak,
    required this.rounds,
    required this.games,
    required this.bests,
    this.hitPct,
    this.hitPctDelta,
    this.c1x,
    this.c1Core,
    this.c1Edge,
    this.ninetyPctDistance,
    this.monthPcts = const [],
    this.isMonthPctC1x = false,
    this.favoriteWeekday,
  });

  /// Putts in each month, January first. Always 12 long.
  final List<int> monthPutts;

  /// Putts on each day that had any.
  final Map<DateTime, int> dayPutts;

  /// Most days in a row with putts, within the year.
  final int longestStreak;

  /// Rounds played in the year.
  final int rounds;

  /// Rounds per game, most played first. Rounds of a game the app has no
  /// identity for are only part of [rounds].
  final List<YearRecapGame> games;

  /// The records set in the year, most played game first.
  final List<YearRecapBest> bests;

  /// Hit rate over the whole year, 0-100.
  final double? hitPct;

  /// Percentage points on the year before, negative for a drop. Null when that
  /// year had too little putting, or nothing changed.
  final int? hitPctDelta;

  /// The C1 scores of the Progress tab. Each is null without enough putts from
  /// every distance it is made of.
  final YearRecapScore? c1x;
  final YearRecapScore? c1Core;
  final YearRecapScore? c1Edge;

  /// How far out nine of ten putts go in. Null without enough putts from the
  /// C1 core.
  final YearRecapDistance? ninetyPctDistance;

  /// Each month's C1X, January first, or its hit rate when too few months have
  /// a C1X to compare. Null for a month without enough putts.
  final List<double?> monthPcts;

  /// Whether [monthPcts] are C1X.
  final bool isMonthPctC1x;

  /// The weekday ([DateTime.weekday]) with most putting days. Null when no
  /// single one stands out.
  final int? favoriteWeekday;

  /// The year's key figure: the C1X, or the plain hit rate for a player
  /// without enough putts for one. A hit rate says as much about where a player
  /// putted from as about how well; C1X weighs every distance the same.
  YearRecapScore? get keyScore {
    final hitPct = this.hitPct;
    return c1x ??
        (hitPct == null ? null : YearRecapScore(hitPct, delta: hitPctDelta));
  }

  /// The month with the best of [monthPcts].
  ({int month, double pct})? get bestMonth {
    ({int month, double pct})? best;
    for (final (i, pct) in monthPcts.indexed) {
      if (pct != null && pct > (best?.pct ?? 0)) {
        best = (month: i + 1, pct: pct);
      }
    }
    return best;
  }

  /// How much was putted on each day of [dayPutts], next to the other days: 1
  /// for the third with fewest putts, up to 3 for the third with most. By rank,
  /// so one huge day doesn't make all the others look like nothing.
  Map<DateTime, int> get dayLevels {
    final counts = dayPutts.values.toList()..sort();
    if (counts.isEmpty) return const {};
    final low = counts[counts.length ~/ 3];
    final high = counts[counts.length * 2 ~/ 3];
    return {
      for (final MapEntry(:key, :value) in dayPutts.entries)
        key:
            1 + (value >= low ? 1 : 0) + (value > low && value >= high ? 1 : 0),
    };
  }

  /// The month with most putts, 1-12.
  int get topMonth {
    var top = 0;
    for (var i = 1; i < monthPutts.length; i++) {
      if (monthPutts[i] > monthPutts[top]) top = i;
    }
    return top + 1;
  }

  /// The day with most putts, the first of them on a tie.
  MapEntry<DateTime, int>? get biggestDay {
    MapEntry<DateTime, int>? biggest;
    for (final day in dayPutts.entries) {
      if (biggest == null || day.value > biggest.value) biggest = day;
    }
    return biggest;
  }

  /// Rounds not covered by [games].
  int get otherRounds {
    final listed = games.fold(0, (sum, game) => sum + game.rounds);
    return rounds > listed ? rounds - listed : 0;
  }
}

/// A percentage of the year, and its change in points on the year before.
class YearRecapScore {
  const YearRecapScore(this.pct, {this.delta});

  /// 0-100.
  final double pct;

  /// Negative for a drop. Null with nothing to compare with, or no change.
  final int? delta;
}

/// A distance in the player's own unit, and its change on the year before.
class YearRecapDistance {
  const YearRecapDistance(this.value, {required this.isFeet, this.delta});

  final double value;
  final bool isFeet;

  /// Negative for a drop. Null with nothing to compare with, or no change.
  final double? delta;
}

/// How much one game was played in the year, all its setups together.
class YearRecapGame {
  const YearRecapGame({required this.game, required this.rounds});

  final GameIdentity game;
  final int rounds;
}

/// The best score of the year in one setup of a game.
class YearRecapBest {
  const YearRecapBest({
    required this.game,
    required this.setup,
    required this.score,
    this.previous,
  });

  final GameIdentity game;

  /// The setup it was played at, as stored behind the game's key: `3` for
  /// `twenty3`. Empty for a game with only one.
  final String setup;

  final int score;

  /// The record it beat. Null in a player's first year, where there was none.
  final int? previous;
}
