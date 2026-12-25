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
    this.bestHitMonth,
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

  /// The month with the best hit rate, among those with enough putts to say.
  final ({int month, double hitPct})? bestHitMonth;

  /// The weekday ([DateTime.weekday]) with most putting days. Null when no
  /// single one stands out.
  final int? favoriteWeekday;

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
