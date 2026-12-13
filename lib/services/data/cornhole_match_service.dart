import 'dart:math' as math;

import 'package:dgputt/services/data/player_distance_curve.dart';

/// How the opponent's putting this match compares with their programmed
/// skill at the chosen distance.
enum OpponentForm {
  /// Made noticeably more than their skill level says they should.
  hot,

  /// Within the ordinary spread for their skill.
  steady,

  /// Made noticeably fewer than their skill level says they should.
  cold,
}

/// Everything the post-match cornhole summary says beyond the score itself.
///
/// The centrepiece is [winProbability]: the chance the *player as they
/// normally putt* beats this opponent over a full match, computed exactly
/// from the game's rules rather than eyeballed from the score. That turns a
/// single result into a matchup - a win as the underdog is an upset, a loss
/// as the favourite is variance - which is what makes the copy worth reading.
class CornholeMatchInsight {
  const CornholeMatchInsight({
    required this.won,
    required this.playerScore,
    required this.opponentScore,
    required this.opponentName,
    required this.winProbability,
    required this.baselineMeasured,
    required this.playerRate,
    required this.opponentSkillRate,
    required this.opponentMatchRate,
    required this.opponentForm,
  });

  final bool won;
  final int playerScore;
  final int opponentScore;

  /// Short display name, capitalised ("Sam", "Taylor").
  final String opponentName;

  /// Pre-match chance the player wins, from [playerRate] against
  /// [opponentSkillRate] under the real match rules.
  final double winProbability;

  /// Whether [playerRate] is measured from the player's own cornhole putts at
  /// this distance rather than inferred from the population curve. Inferred
  /// odds are still worth quoting - they come from the player's cornhole
  /// level overall - but the copy hedges them.
  final bool baselineMeasured;

  /// The player's per-putt make rate at the chosen distance.
  final double playerRate;

  /// The opponent's programmed per-putt rate at the chosen distance.
  final double opponentSkillRate;

  /// What the opponent actually made this match.
  final double opponentMatchRate;

  final OpponentForm opponentForm;

  /// Win chance as a 1–99 whole percentage - never 0 or 100, since the match
  /// model never makes either putter certain.
  int get winPercent => (winProbability * 100).round().clamp(1, 99);

  bool get favored => winProbability >= 0.55;

  bool get underdog => winProbability <= 0.45;

  /// The verdict line: celebrates a win, comforts or needles a loss, sized to
  /// how likely the result was.
  String get headline {
    if (won) {
      if (underdog) return 'Sensational';
      if (favored) {
        return winProbability >= 0.75 ? 'Well earned' : 'Never in doubt';
      }
      return 'You settled it';
    }
    if (favored) {
      return winProbability >= 0.75 ? 'Off day' : 'That one got away';
    }
    if (underdog) return '$opponentName is at another level. For now';
    return 'Coin flip';
  }

  /// The odds stated as a frequency, which lands better than a percentage:
  /// "you win this matchup 68 of 100 times".
  String get oddsLine {
    final base = 'You win this matchup $winPercent of 100 times';
    return baselineMeasured
        ? base
        : '$base - play more cornhole from this distance to sharpen the odds';
  }

  /// Names the opponent's form when it strayed from their skill level; null
  /// for an ordinary day, since "Sam putted like Sam" is not worth a line.
  String? get formLine {
    final actual = (opponentMatchRate * 100).round();
    final usual = (opponentSkillRate * 100).round();
    switch (opponentForm) {
      case OpponentForm.hot:
        return won
            ? '$opponentName ran hot - $actual% made against a usual $usual% - '
                  'and you still won'
            : '$opponentName ran hot: $actual% made against a usual $usual%. '
                  'You caught them on a good day';
      case OpponentForm.cold:
        return won
            ? '$opponentName was off tonight - $actual% against a usual '
                  '$usual% - and you cashed in'
            : '$opponentName was off tonight ($actual% against a usual '
                  '$usual%) and still won. Best not to dwell on it';
      case OpponentForm.steady:
        return null;
    }
  }
}

/// Builds the post-match insight for cornhole.
///
/// The player's side of the matchup is their cornhole record at the chosen
/// distance - every earlier match, not this one, so the odds describe the
/// matchup itself rather than the result being judged.
///
/// Cornhole only, deliberately. The odds answer "how do I fare against this
/// bot", and that is a question about how the player putts *in a match*, with
/// a scoreboard running - which is not the same person who putts a practice
/// set. The data supports the narrowing: a match is a fixed two putts per set
/// from one distance, so cornhole's own per-distance record is clean rather
/// than censored, and a single match already clears [PlayerDistanceCurve]'s
/// evidence bar at that rung.
class CornholeMatchService {
  const CornholeMatchService();

  /// `statsPerGame` key stems that hold cornhole rounds. `charlotte` is the
  /// game's former name and still keys older rounds; dropping it would quietly
  /// hide a long-time player's earliest cornhole history.
  static const List<String> statsKeyPrefixes = ['cornhole', 'charlotte'];

  /// A set is 2 putts; 2 hits score 3 points, otherwise a point per hit.
  static const int _putts = 2;

  /// First to this many points wins - but only clear of the opponent, so
  /// tied scores at or past it play on.
  static const int _target = 11;

  /// How many round-putt standard deviations off their skill rate the
  /// opponent must land before their form earns a line. One sigma keeps the
  /// line rare enough to mean something without waiting for the extremes.
  static const double _formZ = 1.0;

  CornholeMatchInsight build({
    required Map? stats,
    required DateTime date,
    required int distanceIndex,
    required String opponentName,
    required double opponentSkillRate,
    required int playerScore,
    required int opponentScore,
    required int opponentHits,
    required int opponentPutts,
  }) {
    final curve = PlayerDistanceCurve.forGames(
      stats: stats,
      date: date,
      keyPrefixes: statsKeyPrefixes,
    );
    final playerRate = curve.rateAt(distanceIndex);
    final opponentMatchRate = opponentPutts > 0
        ? opponentHits / opponentPutts
        : opponentSkillRate;

    return CornholeMatchInsight(
      won: playerScore > opponentScore,
      playerScore: playerScore,
      opponentScore: opponentScore,
      opponentName: opponentName,
      winProbability: winProbability(
        playerRate: playerRate,
        opponentRate: opponentSkillRate,
      ),
      baselineMeasured: curve.isMeasured(distanceIndex),
      playerRate: playerRate,
      opponentSkillRate: opponentSkillRate,
      opponentMatchRate: opponentMatchRate,
      opponentForm: _form(
        skillRate: opponentSkillRate,
        hits: opponentHits,
        putts: opponentPutts,
      ),
    );
  }

  static OpponentForm _form({
    required double skillRate,
    required int hits,
    required int putts,
  }) {
    if (putts <= 0) return OpponentForm.steady;
    final rate = skillRate.clamp(0.01, 0.99);
    final sd = math.sqrt(putts * rate * (1 - rate));
    if (sd <= 0) return OpponentForm.steady;
    final z = (hits - putts * rate) / sd;
    if (z >= _formZ) return OpponentForm.hot;
    if (z <= -_formZ) return OpponentForm.cold;
    return OpponentForm.steady;
  }

  /// The exact chance a putter making [playerRate] beats one making
  /// [opponentRate] over a full match, under the real rules: 2 putts a set,
  /// 3 points for a pair, first to 11 clear of the opponent.
  ///
  /// Solved as an absorbing walk over the score states. Both scores stay at
  /// or below 10 while the match is live - any set that pushes either past
  /// that either ends the match or lands a tie. From a tie at 10-all or
  /// beyond, the match ends on the first set the putters score differently,
  /// so that tail collapses to a single conditional probability instead of
  /// an unbounded walk.
  static double winProbability({
    required double playerRate,
    required double opponentRate,
  }) {
    final p = _setPoints(playerRate.clamp(0.01, 0.99).toDouble());
    final q = _setPoints(opponentRate.clamp(0.01, 0.99).toDouble());

    // From a tie at 10-all or beyond: whoever first outscores the other in a
    // set wins, so condition on the set not being tied.
    var playerEdge = 0.0;
    var opponentEdge = 0.0;
    for (final MapEntry(key: pa, value: probA) in p.entries) {
      for (final MapEntry(key: pb, value: probB) in q.entries) {
        if (pa > pb) playerEdge += probA * probB;
        if (pb > pa) opponentEdge += probA * probB;
      }
    }
    final tieWin = playerEdge / (playerEdge + opponentEdge);

    // win[a][b] - chance of winning from a live score of a–b. A set where
    // neither putter scores loops the state, so divide it out rather than
    // walk it.
    final win = List.generate(_target, (_) => List.filled(_target, 0.0));
    for (var sum = 2 * (_target - 1); sum >= 0; sum--) {
      for (var a = math.min(sum, _target - 1); a >= 0; a--) {
        final b = sum - a;
        if (b < 0 || b >= _target) continue;
        var value = 0.0;
        var loop = 0.0;
        for (final MapEntry(key: pa, value: probA) in p.entries) {
          for (final MapEntry(key: pb, value: probB) in q.entries) {
            final prob = probA * probB;
            if (pa == 0 && pb == 0) {
              loop += prob;
              continue;
            }
            final na = a + pa;
            final nb = b + pb;
            if (na >= _target || nb >= _target) {
              if (na > nb) {
                value += prob;
              } else if (na == nb) {
                value += prob * tieWin;
              }
            } else {
              value += prob * win[na][nb];
            }
          }
        }
        win[a][b] = value / (1 - loop);
      }
    }
    return win[0][0];
  }

  /// Points scored in one set at make rate [rate]: 0, 1, or 3 (a made pair
  /// scores double).
  static Map<int, double> _setPoints(double rate) => {
    0: math.pow(1 - rate, _putts).toDouble(),
    1: _putts * rate * (1 - rate),
    3: math.pow(rate, _putts).toDouble(),
  };
}
