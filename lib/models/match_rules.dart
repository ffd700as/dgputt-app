import 'dart:math' as math;

import 'package:dgputt/models/format_config.dart';

/// One player's results on a bracket match side, station by station.
/// [timeMs] is their time with penalties (Time rounds); [timeFinal] says it
/// can no longer change (clock stopped on the last station, or saved).
/// [timeUpEnd] is the station sequences that count once their time limit
/// ran out, null while time is left or without a time limit.
typedef MatchMember = ({
  List<int> hits,
  List<int> putts,
  List<int>? masks,
  int timeMs,
  bool timeFinal,
  int? timeUpEnd,
});

/// One side of a bracket match: a player, or a doubles team. A one-player
/// doubles team counts double, as in events.
class MatchSide {
  const MatchSide({required this.members, required this.doubles});

  final List<MatchMember> members;
  final bool doubles;

  int get factor => doubles && members.length == 1 ? 2 : 1;
}

/// How regulation stands in a bracket match, for win conditions other than
/// Score. Level on the win condition, hit percentage decides; a tie on
/// that too goes to tie-break stations.
class MatchRegulation {
  const MatchRegulation({
    required this.decided,
    required this.stations,
    this.winner,
  });

  /// Regulation is over: a side won it, or it ended level.
  final bool decided;

  /// 0 for side A, 1 for side B; null while undecided or when tied.
  final int? winner;

  /// Station pages regulation runs to: the station it ended on, or while
  /// it's open, as far as either side can play so far.
  final int stations;

  bool get tied => decided && winner == null;
}

/// Tie-break stations after a tied regulation: totals compared after each
/// station both sides have finished.
class MatchTieBreak {
  const MatchTieBreak({required this.stations, this.winner});

  /// 0 for side A, 1 for side B; null while still level.
  final int? winner;

  /// Tie-break pages to show: those played, plus the next while level.
  final int stations;
}

/// Bracket match rules per win condition, built on the round progress the
/// events use, so a match is decided the same way an event ranks players.
extension MatchRules on FormatConfig {
  /// Win conditions decided by [matchRegulation] in brackets. Plain Score
  /// keeps the bracket's points comparison.
  bool get usesMatchRule =>
      isTargetRound ||
      isHorse ||
      isTimeRound ||
      isScoreTiesOnTime ||
      isGauntlet ||
      isByMakes ||
      isTimeLimit;

  /// Regulation result between sides [a] and [b].
  ///
  /// - Target score: stations repeat; it ends after the first station both
  ///   sides played where either reached the target. Fewer stations wins,
  ///   then more points.
  /// - HORSE / Survival: stations repeat until a side is out; the side
  ///   still in wins. Out on the same station is level.
  /// - Time: every station once; the lower time (with penalties) wins.
  /// - Score settled on time: every station once; more points wins, then
  ///   the lower time. Level on both goes straight to tie-break.
  /// - Gauntlet: each player climbs their own ladder; fewer putts down wins,
  ///   and coming down beats not coming down.
  /// - Score by makes: each player at their own station; decided once both
  ///   sides played every attempt, more points wins.
  /// - Time limit: each player's stations up to their own buzzer; decided
  ///   once every player's time ran out and that station is in, more
  ///   points wins.
  ///
  /// A lap limit running out decides on points (target) or fewest misses
  /// (HORSE / Survival). Still level, the higher hit percentage over the
  /// regulation stations wins; only an equal percentage is a tie.
  MatchRegulation matchRegulation(MatchSide a, MatchSide b) {
    final MatchRegulation reg = isGauntlet
        ? _gauntletRegulation(a, b)
        : isByMakes
        ? _byMakesRegulation(a, b)
        : isTimeLimit
        ? _timeLimitRegulation(a, b)
        : isScoreTiesOnTime
        ? _scoreTimeRegulation(a, b)
        : isTimeRound
        ? _timeRegulation(a, b)
        : isHorse
        ? _horseRegulation(a, b)
        : isExactTarget
        ? _exactTargetRegulation(a, b)
        : _targetRegulation(a, b);
    // Score settles its own ties on time; hit percentage isn't used.
    if (!reg.tied || isScoreTiesOnTime) return reg;
    return MatchRegulation(
      decided: true,
      stations: reg.stations,
      winner: _higherHitRate(a, b, reg.stations),
    );
  }

  /// Side with the higher hit percentage (hits over putts taken) over the
  /// first [stations] station sequences, or null when equal. Compared by
  /// cross-multiplying, so no rounding decides it.
  static int? _higherHitRate(MatchSide a, MatchSide b, int stations) {
    ({int hits, int putts}) totals(MatchSide side) {
      int hits = 0;
      int putts = 0;
      for (final MatchMember m in side.members) {
        for (int s = 0; s < stations; s++) {
          hits += s < m.hits.length ? m.hits[s] : 0;
          putts += s < m.putts.length ? m.putts[s] : 0;
        }
      }
      return (hits: hits, putts: putts);
    }

    final ta = totals(a);
    final tb = totals(b);
    // hitsA / puttsA vs hitsB / puttsB; a side with no putts rates 0.
    final int rateA = ta.putts == 0 ? 0 : ta.hits * math.max(tb.putts, 1);
    final int rateB = tb.putts == 0 ? 0 : tb.hits * math.max(ta.putts, 1);
    return _higher(rateA, rateB);
  }

  /// [MatchTieBreak] from each side's tie-break hits and putts. Each
  /// tie-break station has [putts] putts.
  static MatchTieBreak tieBreak({
    required List<int> hitsA,
    required List<int> puttsA,
    required List<int> hitsB,
    required List<int> puttsB,
    required int putts,
  }) {
    int played(List<int> p) {
      int n = 0;
      while (n < p.length && p[n] >= putts && putts > 0) {
        n++;
      }
      return n;
    }

    final int both = math.min(played(puttsA), played(puttsB));
    int totalA = 0;
    int totalB = 0;
    for (int i = 0; i < both; i++) {
      totalA += i < hitsA.length ? hitsA[i] : 0;
      totalB += i < hitsB.length ? hitsB[i] : 0;
      if (totalA != totalB) {
        return MatchTieBreak(stations: i + 1, winner: totalA > totalB ? 0 : 1);
      }
    }
    return MatchTieBreak(stations: both + 1);
  }

  // --- helpers -------------------------------------------------------------

  /// True when [m] finished station sequence [s]: all its putts in, or in
  /// Survival all of them made (misses add putts), or with lose missed
  /// putts any entry.
  bool _memberPlayed(MatchMember m, int s) {
    final StationDef st = stations[stationIndexForSequence(s)];
    final int p = s < m.putts.length ? m.putts[s] : 0;
    if (isSurvival) {
      final int h = s < m.hits.length ? m.hits[s] : 0;
      return p > 0 && h >= st.putts;
    }
    // Lose missed putts and Gauntlet: the putts vary (with the lives left,
    // or the player's own station), so anything entered is played.
    // Exact target: the putts drop near the target.
    if (isLosePutts || perPlayerStation || isExactTarget) return p > 0;
    return p >= st.putts;
  }

  /// Station sequences [side] has played in a row from the start.
  int _playedCount(MatchSide side, int limit) {
    int k = 0;
    while (k < limit && side.members.every((m) => _memberPlayed(m, k))) {
      k++;
    }
    return k;
  }

  /// [side]'s points for station sequence [s].
  int _pointsAt(MatchSide side, int s) {
    int total = 0;
    for (final MatchMember m in side.members) {
      final List<int>? masks = m.masks;
      total += stationPointsAt(
        stationIndexForSequence(s),
        s < m.hits.length ? m.hits[s] : 0,
        madeMask: (masks != null && s < masks.length) ? masks[s] : null,
      );
    }
    return total * side.factor;
  }

  static int? _higher(int a, int b) => a == b ? null : (a > b ? 0 : 1);

  MatchRegulation _targetRegulation(MatchSide a, MatchSide b) {
    final int limit = maxSequences;
    final int playedA = _playedCount(a, limit);
    final int playedB = _playedCount(b, limit);
    final int both = math.min(playedA, playedB);
    int pointsA = 0;
    int pointsB = 0;
    for (int s = 0; s < both; s++) {
      pointsA += _pointsAt(a, s);
      pointsB += _pointsAt(b, s);
      final bool reachedA = pointsA >= targetScore;
      final bool reachedB = pointsB >= targetScore;
      if (reachedA || reachedB) {
        final int? winner = reachedA && !reachedB
            ? 0
            : (reachedB && !reachedA ? 1 : _higher(pointsA, pointsB));
        return MatchRegulation(decided: true, stations: s + 1, winner: winner);
      }
    }
    if (both >= limit) {
      return MatchRegulation(
        decided: true,
        stations: limit,
        winner: _higher(pointsA, pointsB),
      );
    }
    return MatchRegulation(
      decided: false,
      stations: math.min(limit, math.max(playedA, playedB) + 1),
    );
  }

  /// Exact target: [side]'s walk to the target, its points counted
  /// [MatchSide.factor] times.
  ({
    int points,
    List<int> memberPoints,
    int entered,
    List<int> memberEntered,
    int? reachedAt,
    int nextPutts,
  })
  _exactWalkOf(MatchSide side) => exactWalk([
    for (final MatchMember m in side.members)
      (hits: m.hits, putts: m.putts, masks: m.masks),
  ], factor: side.factor);

  /// Exact target: the first side to hit the target exactly wins, once the
  /// other has played that station too; on the same station it's level.
  /// Neither by the lap limit: the closer (more points) wins.
  MatchRegulation _exactTargetRegulation(MatchSide a, MatchSide b) {
    final int limit = maxSequences;
    final wa = _exactWalkOf(a);
    final wb = _exactWalkOf(b);
    final int? ra = wa.reachedAt;
    final int? rb = wb.reachedAt;
    final int? first = ra == null ? rb : (rb == null ? ra : math.min(ra, rb));
    if (first != null) {
      final bool aIn = ra == first || wa.entered >= first;
      final bool bIn = rb == first || wb.entered >= first;
      if (aIn && bIn) {
        final int? winner = ra == first && rb != first
            ? 0
            : (rb == first && ra != first ? 1 : null);
        return MatchRegulation(decided: true, stations: first, winner: winner);
      }
    } else if (wa.entered >= limit && wb.entered >= limit) {
      return MatchRegulation(
        decided: true,
        stations: limit,
        winner: _higher(wa.points, wb.points),
      );
    }
    return MatchRegulation(
      decided: false,
      stations: math.min(limit, math.max(wa.entered, wb.entered) + 1),
    );
  }

  TargetProgress _horseProgress(MatchSide side) => teamHorseProgress([
    for (final MatchMember m in side.members) (hits: m.hits, putts: m.putts),
  ], soloCountsDouble: side.doubles);

  MatchRegulation _horseRegulation(MatchSide a, MatchSide b) {
    final int limit = maxSequences;
    final TargetProgress pa = _horseProgress(a);
    final TargetProgress pb = _horseProgress(b);
    // Stations a side has settled: played, or the one it went out on.
    int settled(TargetProgress p) => p.eliminatedAt ?? p.entered;
    final int both = math.min(settled(pa), settled(pb));
    for (int k = 1; k <= both; k++) {
      final bool outA = (pa.eliminatedAt ?? limit + 1) <= k;
      final bool outB = (pb.eliminatedAt ?? limit + 1) <= k;
      if (outA || outB) {
        final int? winner = outA && outB ? null : (outA ? 1 : 0);
        return MatchRegulation(decided: true, stations: k, winner: winner);
      }
    }
    if (both >= limit) {
      // Lap limit out with both still in: fewest misses.
      return MatchRegulation(
        decided: true,
        stations: limit,
        winner: _higher(pb.misses, pa.misses),
      );
    }
    int next(TargetProgress p) => p.eliminatedAt ?? p.entered + 1;
    return MatchRegulation(
      decided: false,
      stations: math.min(limit, math.max(next(pa), next(pb))),
    );
  }

  /// Every station played by both sides and every clock stopped.
  bool _allTimed(MatchSide a, MatchSide b) {
    final int n = stations.length;
    return _playedCount(a, n) >= n &&
        _playedCount(b, n) >= n &&
        [...a.members, ...b.members].every((m) => m.timeFinal);
  }

  /// [side]'s time; a one-player doubles team counts double.
  static int _sideTime(MatchSide side) =>
      side.members.fold<int>(0, (sum, m) => sum + m.timeMs) * side.factor;

  MatchRegulation _timeRegulation(MatchSide a, MatchSide b) {
    final int n = stations.length;
    if (!_allTimed(a, b)) return MatchRegulation(decided: false, stations: n);
    // Lower time wins.
    return MatchRegulation(
      decided: true,
      stations: n,
      winner: _higher(_sideTime(b), _sideTime(a)),
    );
  }

  MatchRegulation _scoreTimeRegulation(MatchSide a, MatchSide b) {
    final int n = stations.length;
    if (!_allTimed(a, b)) return MatchRegulation(decided: false, stations: n);
    int points(MatchSide side) {
      int total = 0;
      for (int s = 0; s < n; s++) {
        total += _pointsAt(side, s);
      }
      return total;
    }

    // More points wins; equal points, the lower time.
    return MatchRegulation(
      decided: true,
      stations: n,
      winner:
          _higher(points(a), points(b)) ?? _higher(_sideTime(b), _sideTime(a)),
    );
  }

  /// Score by makes: [side]'s points over the first [count] attempts, each
  /// player at the station their makes picked; a one-player doubles team
  /// counts double.
  int _byMakesPoints(MatchSide side, int count) {
    int total = 0;
    for (final MatchMember m in side.members) {
      final List<int> at = byMakesStations(m.hits, count);
      final List<int>? masks = m.masks;
      for (int s = 0; s < count; s++) {
        total += stationPointsAt(
          at[s],
          s < m.hits.length ? m.hits[s] : 0,
          madeMask: (masks != null && s < masks.length) ? masks[s] : null,
        );
      }
    }
    return total * side.factor;
  }

  MatchRegulation _byMakesRegulation(MatchSide a, MatchSide b) {
    final int limit = maxSequences;
    final int playedA = _playedCount(a, limit);
    final int playedB = _playedCount(b, limit);
    if (playedA < limit || playedB < limit) {
      return MatchRegulation(
        decided: false,
        stations: math.min(limit, math.max(playedA, playedB) + 1),
      );
    }
    return MatchRegulation(
      decided: true,
      stations: limit,
      winner: _higher(_byMakesPoints(a, limit), _byMakesPoints(b, limit)),
    );
  }

  /// Station sequences [m] played in a row from the start.
  int _memberPlayedCount(MatchMember m) {
    int k = 0;
    while (k < maxSequences && _memberPlayed(m, k)) {
      k++;
    }
    return k;
  }

  /// Time limit: [side]'s points over each player's stations up to their
  /// own buzzer; a one-player doubles team counts double.
  int _timeLimitPoints(MatchSide side) {
    int total = 0;
    for (final MatchMember m in side.members) {
      final int played = _memberPlayedCount(m);
      final int end = m.timeUpEnd == null
          ? played
          : math.min(played, m.timeUpEnd!);
      for (int s = 0; s < end; s++) {
        total += stationPointsAt(
          stationIndexForSequence(s),
          s < m.hits.length ? m.hits[s] : 0,
        );
      }
    }
    return total * side.factor;
  }

  MatchRegulation _timeLimitRegulation(MatchSide a, MatchSide b) {
    final List<MatchMember> all = [...a.members, ...b.members];
    bool done(MatchMember m) =>
        m.timeUpEnd != null && _memberPlayedCount(m) >= m.timeUpEnd!;
    int pages = 1;
    for (final MatchMember m in all) {
      pages = math.max(pages, m.timeUpEnd ?? _memberPlayedCount(m) + 1);
    }
    pages = math.min(pages, maxSequences);
    if (all.isEmpty || !all.every(done)) {
      return MatchRegulation(decided: false, stations: pages);
    }
    return MatchRegulation(
      decided: true,
      stations: pages,
      winner: _higher(_timeLimitPoints(a), _timeLimitPoints(b)),
    );
  }

  /// Gauntlet: where each of [side]'s players stands on their ladder.
  List<GauntletState> _gauntletStates(MatchSide side) => [
    for (final MatchMember m in side.members) gauntletState(m.hits, m.putts),
  ];

  /// Every player of the side came back down, or ran out of putts.
  bool _gauntletDone(List<GauntletState> states) => states.every(
    (st) =>
        st.finishedAt != null ||
        st.outOfAttempts ||
        st.attempts >= maxSequences,
  );

  /// The side's putts so far; a one-player doubles team counts double.
  static int _gauntletPutts(MatchSide side, List<GauntletState> states) =>
      states.fold<int>(0, (sum, st) => sum + st.putts) * side.factor;

  MatchRegulation _gauntletRegulation(MatchSide a, MatchSide b) {
    final List<GauntletState> sa = _gauntletStates(a);
    final List<GauntletState> sb = _gauntletStates(b);
    final bool doneA = _gauntletDone(sa);
    final bool doneB = _gauntletDone(sb);
    final bool downA = sa.every((st) => st.finishedAt != null);
    final bool downB = sb.every((st) => st.finishedAt != null);
    final int puttsA = _gauntletPutts(a, sa);
    final int puttsB = _gauntletPutts(b, sb);
    final int pages = [
      ...sa,
      ...sb,
    ].fold<int>(0, (most, st) => math.max(most, st.attempts));
    // A side down already beats one that has used more putts: putts only
    // go up, and not coming down loses anyway.
    if (downA && !doneB && puttsB > puttsA) {
      return MatchRegulation(decided: true, stations: pages, winner: 0);
    }
    if (downB && !doneA && puttsA > puttsB) {
      return MatchRegulation(decided: true, stations: pages, winner: 1);
    }
    if (!doneA || !doneB) {
      return MatchRegulation(
        decided: false,
        stations: math.min(maxSequences, pages + 1),
      );
    }
    int rank(MatchSide side, List<GauntletState> states) =>
        states.fold<int>(0, (sum, st) => sum + gauntletRankValue(st)) *
        side.factor;
    return MatchRegulation(
      decided: true,
      stations: pages,
      winner: _higher(rank(a, sa), rank(b, sb)),
    );
  }
}
