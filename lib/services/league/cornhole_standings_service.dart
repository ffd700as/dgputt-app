import 'package:dgputt/models/cornhole_models.dart';

/// How an entrant stands in the match they are playing or about to play.
enum CornholeLiveStatus {
  /// Ahead on the sets finalised so far.
  leading,

  /// Behind on the sets finalised so far.
  behind,

  /// Level after at least one finalised set.
  level,

  /// The match has not begun: no set finalised and no score entered.
  notStarted,
}

/// One entrant's tally across a cornhole event's finished matches.
///
/// In doubles the entrant is the team, keyed by its pair id.
class CornholeStanding {
  const CornholeStanding({
    required this.uid,
    required this.wins,
    this.draws = 0,
    required this.hits,
    required this.attempts,
    required this.scoreDiff,
    required this.matchesPlayed,
    required this.roundsPlayed,
    required this.opponentWinPctSum,
    this.ratingOld,
    this.ratingNew,
    this.ratingDelta,
    this.liveStatus,
  });

  final String uid;
  final int wins;

  /// Matches that ended level, which only an event allowing draws records.
  final int draws;
  final int hits;

  /// Putts thrown: two per set played.
  final int attempts;
  final int scoreDiff;

  /// Matches against a real opponent, so byes do not flatter a strength index.
  final int matchesPlayed;

  /// Matches including byes, which is what a win rate is out of.
  final int roundsPlayed;

  /// Opponents' win rates added up, divided by [matchesPlayed] for [sos].
  final double opponentWinPctSum;

  /// Where the entrant's rating stood before their first rated match here,
  /// where it stands after their last, and what this event moved it. All null
  /// where no match of theirs was rated - a doubles match never is.
  final int? ratingOld;
  final int? ratingNew;
  final int? ratingDelta;

  /// Where the entrant stands in their first unfinished match, or null where
  /// they have none.
  final CornholeLiveStatus? liveStatus;

  /// Wins, plus a provisional one while leading the match in progress. The
  /// standings rank on [wins]; only the live table reads this.
  int get liveWins => wins + (liveStatus == CornholeLiveStatus.leading ? 1 : 0);

  /// Match points: 2 for a win, 1 for a draw. Without draws this is twice
  /// [wins], so ranking on it orders the table exactly as wins did.
  int get points => wins * 2 + draws;

  /// [points], plus a provisional win while leading the match in progress.
  int get livePoints =>
      points + (liveStatus == CornholeLiveStatus.leading ? 2 : 0);

  bool get isRated => ratingNew != null && ratingDelta != null;

  /// Share of putts made, or -1 where nothing was thrown, so an entrant who
  /// has not played sorts below one who has rather than above them.
  double get hitPct => attempts <= 0 ? -1 : hits / attempts;

  /// Average opponent win rate, or -1 where no real opponent was faced.
  double get sos => matchesPlayed <= 0
      ? -1
      : (opponentWinPctSum / matchesPlayed).clamp(0.0, 1.0);

  /// Share of available match points taken, so a draw counts as half a win.
  double get winPct =>
      roundsPlayed <= 0 ? 0.0 : (wins + draws * 0.5) / roundsPlayed;
}

/// A cornhole event's standings: every entrant's tally and their place.
class CornholeStandings {
  const CornholeStandings({required this.byUid, required this.ranked});

  static const CornholeStandings empty = CornholeStandings(
    byUid: <String, CornholeStanding>{},
    ranked: <CornholeStanding>[],
  );

  final Map<String, CornholeStanding> byUid;

  /// Entrants best first, in the order [CornholeStandingsService] ranks them.
  final List<CornholeStanding> ranked;

  Iterable<CornholeStanding> get all => byUid.values;

  CornholeStanding? operator [](String? uid) => uid == null ? null : byUid[uid];

  /// Every entrant's 1-based place, keyed by uid.
  ///
  /// Places are strict: two entrants the comparator cannot separate still take
  /// consecutive places, which is how the leaderboard has always numbered them.
  Map<String, int> get places => <String, int>{
    for (int i = 0; i < ranked.length; i++) ranked[i].uid: i + 1,
  };

  /// 1-based place, or 0 where [uid] did not enter.
  int placeOf(String? uid) {
    if (uid == null) return 0;
    final int index = ranked.indexWhere((s) => s.uid == uid);
    return index < 0 ? 0 : index + 1;
  }
}

/// The one place a cornhole event's standings are worked out.
///
/// A cornhole event keeps nothing on its players' event rounds but a finished
/// flag - wins, hits, putts and rating all live on the matches - so both the
/// leaderboard and the shared result card read from here. That is also what
/// keeps the place a card prints the place the leaderboard showed.
class CornholeStandingsService {
  const CornholeStandingsService._();

  static const String byeUid = 'BYE';

  /// Ranking order: match points (2 a win, 1 a draw), then share of putts
  /// made, then strength of schedule, then points difference.
  static int compare(CornholeStanding a, CornholeStanding b) {
    final int byPoints = b.points.compareTo(a.points);
    if (byPoints != 0) return byPoints;

    final int byHits = b.hitPct.compareTo(a.hitPct);
    if (byHits != 0) return byHits;

    final int bySos = b.sos.compareTo(a.sos);
    if (bySos != 0) return bySos;

    return b.scoreDiff.compareTo(a.scoreDiff);
  }

  static CornholeStandings build({
    required Iterable<String> entrantUids,
    required Map<int, List<CornholeMatch>> matchesPerRound,
    Map<String, String> memberToPair = const <String, String>{},
    bool isDoubles = false,
    bool floatingTeams = false,
  }) {
    final List<String> entrantOrder = <String>[
      for (final String uid in entrantUids)
        if (uid.isNotEmpty) uid,
    ];
    final Set<String> entrants = entrantOrder.toSet();
    if (entrants.isEmpty) return CornholeStandings.empty;

    final Map<String, int> wins = <String, int>{for (final e in entrants) e: 0};
    final Map<String, int> draws = <String, int>{
      for (final e in entrants) e: 0,
    };
    final Map<String, int> hits = <String, int>{for (final e in entrants) e: 0};
    final Map<String, int> attempts = <String, int>{
      for (final e in entrants) e: 0,
    };
    final Map<String, int> scoreDiffs = <String, int>{
      for (final e in entrants) e: 0,
    };
    final Map<String, int> matchesPlayed = <String, int>{
      for (final e in entrants) e: 0,
    };
    final Map<String, int> roundsPlayed = <String, int>{
      for (final e in entrants) e: 0,
    };
    final Map<String, int> ratingOld = <String, int>{};
    final Map<String, int> ratingNew = <String, int>{};
    final Map<String, int> ratingDelta = <String, int>{};

    bool isBye(Map<String, dynamic> side) {
      return side['uid']?.toString() == byeUid;
    }

    /// The member uids a match side recorded, which is what a floating team
    /// leaves behind once the team itself is gone.
    List<String> memberUidsOf(Map<String, dynamic> side) {
      final Object? raw = side['members'];
      if (raw is! List) return const <String>[];
      return <String>[
        for (final Object? m in raw)
          if (m is Map && m['uid'] != null) m['uid'].toString(),
      ];
    }

    /// The entrants a match side counts towards.
    ///
    /// One entrant, except with floating teams: those teams last a single
    /// round, so the standings are kept per player and both members take the
    /// team's result.
    List<String> entrantsFor(Map<String, dynamic> side) {
      if (isBye(side)) return const <String>[];
      if (floatingTeams) {
        return <String>[
          for (final String uid in memberUidsOf(side))
            if (entrants.contains(uid)) uid,
        ];
      }
      final String uid = side['uid']?.toString() ?? '';
      if (uid.isEmpty) return const <String>[];
      // A match names its players by account; in doubles the standings are the
      // team's, so fold a member onto their pair.
      final String folded = (!isDoubles || entrants.contains(uid))
          ? uid
          : (memberToPair[uid] ?? uid);
      return entrants.contains(folded) ? <String>[folded] : const <String>[];
    }

    /// The putts an entrant threw on [side]: their own where the team was
    /// floating, otherwise the side's, which is the team's.
    List<int> sequencesFor(Map<String, dynamic> side, String entrant) {
      List<int> asInts(Object? raw) {
        if (raw is! List) return const <int>[];
        return <int>[for (final Object? e in raw) (e as num?)?.toInt() ?? 0];
      }

      if (!floatingTeams) return asInts(side['sequences']);
      final Object? raw = side['members'];
      if (raw is List) {
        for (final Object? m in raw) {
          if (m is Map && m['uid']?.toString() == entrant) {
            return asInts(m['sequences']);
          }
        }
      }
      return const <int>[];
    }

    // Oldest first, so the first rated match holds where a player started the
    // event and the last holds where they ended it.
    final List<CornholeMatch> played = <CornholeMatch>[];
    final List<int> roundIndexes = matchesPerRound.keys.toList()..sort();
    for (final int roundIndex in roundIndexes) {
      played.addAll(
        <CornholeMatch>[...?matchesPerRound[roundIndex]]
          ..sort(CornholeMatch.compareByNumberThenId),
      );
    }

    // Points a side has banked from sets both sides have thrown, so a set one
    // team has entered and the other has not never counts.
    int finalisedPoints(Map<String, dynamic> side, int sets) {
      final Object? raw = side['sequences'];
      if (raw is! List) return 0;
      int total = 0;
      for (int i = 0; i < sets; i++) {
        total += switch (int.tryParse('${raw[i]}') ?? 0) {
          1 => 1,
          2 => 3,
          _ => 0,
        };
      }
      return total;
    }

    int finalisedSets(Map<String, dynamic> side1, Map<String, dynamic> side2) {
      int thrown(Map<String, dynamic> side) {
        final Object? raw = side['sequences'];
        if (raw is! List) return 0;
        int count = 0;
        for (final Object? e in raw) {
          if (e == null) break;
          count++;
        }
        return count;
      }

      final int a = thrown(side1);
      final int b = thrown(side2);
      return a < b ? a : b;
    }

    final Map<String, CornholeLiveStatus> liveStatus =
        <String, CornholeLiveStatus>{};

    for (final CornholeMatch match in played) {
      final List<String> side1 = entrantsFor(match.player1);
      final List<String> side2 = entrantsFor(match.player2);

      if ((match.finished ?? false) != true) {
        // An entrant's first unfinished match is the one they are in.
        if (side1.isEmpty || side2.isEmpty) continue;
        final int sets = finalisedSets(match.player1, match.player2);
        final int a = finalisedPoints(match.player1, sets);
        final int b = finalisedPoints(match.player2, sets);
        final bool notStarted = sets == 0 && match.started != true;
        CornholeLiveStatus statusFor(int mine, int theirs) => notStarted
            ? CornholeLiveStatus.notStarted
            : (mine > theirs
                  ? CornholeLiveStatus.leading
                  : (mine < theirs
                        ? CornholeLiveStatus.behind
                        : CornholeLiveStatus.level));
        for (final String e in side1) {
          liveStatus.putIfAbsent(e, () => statusFor(a, b));
        }
        for (final String e in side2) {
          liveStatus.putIfAbsent(e, () => statusFor(b, a));
        }
        continue;
      }

      final int p1Score = int.tryParse('${match.player1['score'] ?? 0}') ?? 0;
      final int p2Score = int.tryParse('${match.player2['score'] ?? 0}') ?? 0;
      final bool bye1 = isBye(match.player1);
      final bool bye2 = isBye(match.player2);

      for (final String e in side1) {
        scoreDiffs[e] = scoreDiffs[e]! + (p1Score - p2Score);
      }
      for (final String e in side2) {
        scoreDiffs[e] = scoreDiffs[e]! + (p2Score - p1Score);
      }

      // A bye is a win. A match recorded as a draw is a draw. Otherwise the
      // winner flag decides, falling back to the score where the flag was
      // never written.
      final List<String> winners;
      if (match.isDraw) {
        winners = const <String>[];
        for (final String e in <String>[...side1, ...side2]) {
          draws[e] = draws[e]! + 1;
        }
      } else if (bye2) {
        winners = side1;
      } else if (bye1) {
        winners = side2;
      } else if (match.player1['winner'] == true) {
        winners = side1;
      } else if (match.player2['winner'] == true) {
        winners = side2;
      } else if (p1Score > p2Score) {
        winners = side1;
      } else if (p2Score > p1Score) {
        winners = side2;
      } else {
        winners = const <String>[];
      }
      for (final String e in winners) {
        wins[e] = wins[e]! + 1;
      }

      for (final String e in <String>[...side1, ...side2]) {
        roundsPlayed[e] = roundsPlayed[e]! + 1;
      }
      if (side1.isNotEmpty && side2.isNotEmpty) {
        for (final String e in <String>[...side1, ...side2]) {
          matchesPlayed[e] = matchesPlayed[e]! + 1;
        }
      }

      void tallyPutts(String entrant, Map<String, dynamic> side) {
        final List<int> sequences = sequencesFor(side, entrant);
        hits[entrant] =
            hits[entrant]! + sequences.fold<int>(0, (sum, e) => sum + e);
        attempts[entrant] = attempts[entrant]! + sequences.length * 2;
      }

      for (final String e in side1) {
        tallyPutts(e, match.player1);
      }
      for (final String e in side2) {
        tallyPutts(e, match.player2);
      }

      // Cornhole rates as it goes, so an entrant's movement is every rated
      // match of theirs added up, oldest first.
      for (final String entrant in <String>[...side1, ...side2]) {
        final CornholeMatchRatingChange? change = match.ratingChangeFor(
          entrant,
        );
        if (change == null) continue;
        ratingOld.putIfAbsent(entrant, () => change.oldRating);
        ratingNew[entrant] = change.newRating;
        ratingDelta[entrant] = (ratingDelta[entrant] ?? 0) + change.delta;
      }
    }

    // Strength of schedule needs everyone's win rate, so it takes a second
    // pass over the same matches.
    double winPctOf(String uid) {
      final int rounds = roundsPlayed[uid] ?? 0;
      return rounds <= 0
          ? 0.0
          : ((wins[uid] ?? 0) + (draws[uid] ?? 0) * 0.5) / rounds;
    }

    final Map<String, double> opponentWinPctSum = <String, double>{
      for (final e in entrants) e: 0.0,
    };
    for (final CornholeMatch match in played) {
      if ((match.finished ?? false) != true) continue;
      final List<String> side1 = entrantsFor(match.player1);
      final List<String> side2 = entrantsFor(match.player2);
      if (side1.isEmpty || side2.isEmpty) continue;
      // With floating teams an opponent is a team of one or two, so a side's
      // strength is the average of the players who made it up.
      final double side1Pct =
          side1.map(winPctOf).reduce((a, b) => a + b) / side1.length;
      final double side2Pct =
          side2.map(winPctOf).reduce((a, b) => a + b) / side2.length;
      for (final String e in side1) {
        opponentWinPctSum[e] = opponentWinPctSum[e]! + side2Pct;
      }
      for (final String e in side2) {
        opponentWinPctSum[e] = opponentWinPctSum[e]! + side1Pct;
      }
    }

    final Map<String, CornholeStanding> byUid = <String, CornholeStanding>{
      for (final String uid in entrantOrder)
        uid: CornholeStanding(
          uid: uid,
          wins: wins[uid] ?? 0,
          draws: draws[uid] ?? 0,
          hits: hits[uid] ?? 0,
          attempts: attempts[uid] ?? 0,
          scoreDiff: scoreDiffs[uid] ?? 0,
          matchesPlayed: matchesPlayed[uid] ?? 0,
          roundsPlayed: roundsPlayed[uid] ?? 0,
          opponentWinPctSum: opponentWinPctSum[uid] ?? 0.0,
          ratingOld: ratingOld[uid],
          ratingNew: ratingNew[uid],
          ratingDelta: ratingDelta[uid],
          liveStatus: liveStatus[uid],
        ),
    };

    final List<CornholeStanding> ranked = byUid.values.toList()..sort(compare);
    return CornholeStandings(byUid: byUid, ranked: ranked);
  }
}
