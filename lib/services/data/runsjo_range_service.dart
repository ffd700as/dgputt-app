import 'dart:math' as math;

import 'package:dgputt/services/data/normal_range_service.dart';

/// The ladder shape and population wobble for one runsjø level.
///
/// [up] and [down] are the net advances each leg needs; they sum to the
/// level's R. The split is barely identified from round length on its own -
/// the likelihood is nearly flat across splits and symmetric in up/down - but
/// it is *not* free once [rate] and [kappa] are fixed, because those were
/// fitted jointly with one particular split. Pairing them with a different
/// split moves the modelled spread by 13–18%, so each level ships the split
/// it was fitted with.
class RunsjoLadder {
  const RunsjoLadder({
    required this.up,
    required this.down,
    required this.rate,
    required this.kappa,
  });

  /// Net advances for the bottom-to-top leg.
  final int up;

  /// Net advances for the top-to-finish leg.
  final int down;

  /// Population mean per-putt make rate, used until the player has a rate of
  /// their own.
  final double rate;

  /// Runsjø's own fitted concentration. No longer what the band uses - the
  /// spread now comes from the shared rho table like every other game - but
  /// kept because it is what the parity tests check the port against, and
  /// because it records how far the two disagree. See
  /// [RunsjoRangeService.kappaFor].
  final double kappa;

  int get netAdvances => up + down;
}

/// The normal range of runsjø round *lengths*, in putts.
///
/// Runsjø scores a round by how long it took, not by how many putts went in,
/// so the beta-binomial the other games use does not apply. A round is a
/// two-disc walk up and down a ladder - both made advances, one stays, both
/// missed steps back - with the top distance acting as a checkpoint you
/// cannot fall below and the bottom reflecting. That makes the round two
/// first-passage problems in sequence, and its length the convolution of the
/// two leg lengths.
///
/// As with the made-putts games, a single rate badly understates the spread:
/// players do not putt at the same rate every round. The per-putt rate is
/// drawn from `Beta(m*kappa, (1-m)*kappa)` and integrated out, which is what
/// takes the modelled spread from ~1.6x too narrow to within 5% of observed.
///
/// See `Scripts/outputs/runsjo_spread_findings.md` (v2) and
/// `Scripts/runsjo_checkpoint.py`, whose `leg_pmf`/`round_pmf` this ports.
class RunsjoRangeService {
  const RunsjoRangeService();

  /// Stations to carry the recursion to. A level-0 round averages under 8, so
  /// this leaves the tail room to close.
  static const int maxStations = 50;

  /// Rounds of history required before a range is worth showing, matching the
  /// made-putts games.
  static const int minRounds = NormalRangeService.minRounds;

  /// Ladder index whose rho stands for a runsjø round. The ladders sit in the
  /// 6-10m band on the fixed distance ladder, so its middle is the honest
  /// single stand-in for a walk that moves across them.
  static const int _representativeIndex = 4;

  /// The wobble the band uses, read off the shared rho table.
  ///
  /// Worth knowing that this is *narrower* than runsjø's own fit - global rho
  /// works out near kappa 50, against 8-12 fitted at levels 0-2, i.e. roughly
  /// a quarter of the round-to-round movement. The likely reason is that
  /// runsjø's rate is a per-putt average over a ladder that mixes distances,
  /// so its fitted kappa absorbs distance-mix variation that a single-distance
  /// rho never sees. Using the shared value therefore reports a tighter band
  /// than runsjø's own rounds showed; swapping [RunsjoLadder.kappa] back in
  /// here is the one-line reversal.
  static double kappaFor(double rate) => NormalRangeService.kappaFor(
    NormalRangeService.rhoFor(distanceIndex: _representativeIndex, rate: rate),
  );

  /// Beyond this the Beta is narrower than the quadrature can resolve, and
  /// the sensible limit is the single-rate walk anyway.
  static const double _maxKappa = 2000;

  static const double _minRate = 0.02;
  static const double _maxRate = 0.98;

  /// Ladder geometry and wobble per level.
  ///
  /// Levels 0–2 are the three-rung short ladders (R = 5); 3 and up are the
  /// six-rung long ones (R = 11). The long ladders are only quotable because
  /// the cap is modelled as a real outcome: a round that runs out of putts
  /// scores 100 and is counted, rather than being dropped for failing the
  /// completion identity.
  ///
  /// Levels 5–8 carry level 4's geometry and wobble. Their own samples are
  /// 5–46 rounds, far too few to fit, and every long ladder shares R = 11 -
  /// what actually separates them is difficulty, which enters through the
  /// player's own make rate rather than through these constants.
  static const Map<int, RunsjoLadder> ladders = {
    0: RunsjoLadder(up: 2, down: 3, rate: 0.8313, kappa: 8.37),
    1: RunsjoLadder(up: 1, down: 4, rate: 0.7513, kappa: 12.24),
    2: RunsjoLadder(up: 1, down: 4, rate: 0.7275, kappa: 11.71),
    3: RunsjoLadder(up: 4, down: 7, rate: 0.6956, kappa: 26.26),
    4: RunsjoLadder(up: 1, down: 10, rate: 0.7281, kappa: 30.12),
    5: RunsjoLadder(up: 1, down: 10, rate: 0.7281, kappa: 30.12),
    6: RunsjoLadder(up: 1, down: 10, rate: 0.7281, kappa: 30.12),
    7: RunsjoLadder(up: 1, down: 10, rate: 0.7281, kappa: 30.12),
    8: RunsjoLadder(up: 1, down: 10, rate: 0.7281, kappa: 30.12),
  };

  /// Whether a spread can be quoted for [level] at all.
  static bool supportsLevel(int level) => ladders.containsKey(level);

  /// The player's normal round length in putts for [level].
  ///
  /// [hits] and [putts] are their totals over the comparison window, giving
  /// the per-putt rate; [rounds] gates on having enough history. Null when
  /// the level is unmodelled or the history too thin.
  NormalRange? forRound({
    required int level,
    required int hits,
    required int putts,
    required int rounds,
  }) {
    final ladder = ladders[level];
    if (ladder == null || rounds < minRounds || putts <= 0) return null;
    final rate = (hits / putts).clamp(_minRate, _maxRate).toDouble();
    final pmf = _roundLengthInPutts(ladder: ladder, rate: rate);
    if (pmf == null) return null;
    return NormalRangeService.rangeOf(pmf);
  }

  /// The round-length distribution indexed by *putts*, for [NormalRangeService.rangeOf].
  /// Odd entries are zero - every station is two putts.
  List<double>? _roundLengthInPutts({
    required RunsjoLadder ladder,
    required double rate,
  }) {
    final stations = mixedRoundPmf(
      ladder: ladder,
      rate: rate,
      kappa: kappaFor(rate),
    );
    if (stations == null) return null;
    final byPutts = List<double>.filled(2 * maxStations + 1, 0);
    for (var n = 0; n < stations.length; n++) {
      byPutts[2 * n] = stations[n];
    }
    return byPutts;
  }

  /// One leg: the chance a first passage to [netAdvances] takes exactly n
  /// stations, for n = 0..[maxStations].
  ///
  /// Sums to less than 1 - the remainder is the paths still walking at the
  /// cap, which [roundPmf] resolves.
  ///
  /// [dropReflected] routes a back-step at the boundary into a dead state
  /// instead of bouncing. That is *not* how the game plays; it reproduces the
  /// conditioning the published fit was made under, where the completion
  /// identity `hits - putts/2 == R` silently excluded any round that bounced
  /// off the bottom. Kept so the port stays checkable against those figures.
  static List<double> legPmf({
    required double rate,
    required int netAdvances,
    bool dropReflected = false,
  }) {
    final advance = rate * rate;
    final back = (1 - rate) * (1 - rate);
    final stay = 1 - advance - back;

    final state = List<double>.filled(netAdvances, 0)..[0] = 1;
    final pmf = List<double>.filled(maxStations + 1, 0);

    for (var n = 1; n <= maxStations; n++) {
      final next = List<double>.filled(netAdvances, 0);
      var done = 0.0;
      for (var i = 0; i < netAdvances; i++) {
        final mass = state[i];
        if (mass == 0) continue;
        if (i + 1 >= netAdvances) {
          done += mass * advance;
        } else {
          next[i + 1] += mass * advance;
        }
        next[i] += mass * stay;
        // A miss steps back, except at the boundary, where the bottom rung
        // reflects: two putts spent, no ground lost.
        if (i > 0) {
          next[i - 1] += mass * back;
        } else if (!dropReflected) {
          next[0] += mass * back;
        }
      }
      pmf[n] = done;
      state.setAll(0, next);
    }
    return pmf;
  }

  /// Both legs convolved: the chance a whole round takes n stations.
  ///
  /// The game stops you at 100 putts whether or not the ladder is cleared, so
  /// by default every path still walking at [maxStations] lands on the cap as
  /// a real outcome rather than being renormalised out of existence. That
  /// matters most exactly where it used to be dropped: at the long ladders a
  /// seventh of rounds end there, and a band fitted only to the ones that
  /// finished would quietly describe the good days.
  ///
  /// [conditionOnClean] instead drops that mass and renormalises, reproducing
  /// the published fit's conditioning for the parity tests.
  static List<double>? roundPmf({
    required RunsjoLadder ladder,
    required double rate,
    bool conditionOnClean = false,
  }) {
    final up = legPmf(
      rate: rate,
      netAdvances: ladder.up,
      dropReflected: conditionOnClean,
    );
    final down = legPmf(
      rate: rate,
      netAdvances: ladder.down,
      dropReflected: conditionOnClean,
    );
    final out = List<double>.filled(maxStations + 1, 0);
    for (var a = 1; a <= maxStations; a++) {
      final mass = up[a];
      if (mass == 0) continue;
      for (var b = 1; a + b <= maxStations; b++) {
        out[a + b] += mass * down[b];
      }
    }
    var total = out.fold<double>(0, (sum, v) => sum + v);
    if (!conditionOnClean) {
      final unfinished = 1 - total;
      if (unfinished > 0) {
        out[maxStations] += unfinished;
        total += unfinished;
      }
    }
    if (total <= 0 || !total.isFinite) return null;
    return [for (final v in out) v / total];
  }

  /// [roundPmf] with the per-putt rate integrated over its round-to-round
  /// wobble, `Beta(mean*kappa, (1-mean)*kappa)`, by 48-node Gauss–Legendre.
  ///
  /// Falls back to the single-rate walk when the Beta is too concentrated for
  /// the quadrature to resolve - which is also the correct limit as kappa
  /// grows without bound.
  static List<double>? mixedRoundPmf({
    required RunsjoLadder ladder,
    required double rate,
    required double kappa,
    bool conditionOnClean = false,
  }) {
    if (!(kappa > 0) || kappa >= _maxKappa) {
      return roundPmf(
        ladder: ladder,
        rate: rate,
        conditionOnClean: conditionOnClean,
      );
    }
    final alpha = rate * kappa;
    final beta = (1 - rate) * kappa;
    final logBeta =
        _logGamma(alpha + beta) - _logGamma(alpha) - _logGamma(beta);

    final acc = List<double>.filled(maxStations + 1, 0);
    var norm = 0.0;
    for (var i = 0; i < _nodes.length; i++) {
      final t = _nodes[i];
      if (t <= 1e-6 || t >= 1 - 1e-6) continue;
      final density = math.exp(
        logBeta + (alpha - 1) * math.log(t) + (beta - 1) * math.log(1 - t),
      );
      if (!density.isFinite || density <= 0) continue;
      final pmf = roundPmf(
        ladder: ladder,
        rate: t,
        conditionOnClean: conditionOnClean,
      );
      if (pmf == null) continue;
      final weight = _weights[i] * density;
      for (var n = 0; n < pmf.length; n++) {
        acc[n] += weight * pmf[n];
      }
      norm += weight;
    }
    if (norm <= 0 || !norm.isFinite) {
      return roundPmf(
        ladder: ladder,
        rate: rate,
        conditionOnClean: conditionOnClean,
      );
    }
    return [for (final v in acc) v / norm];
  }

  /// Lanczos log-gamma, enough for the Beta normalising constant.
  static double _logGamma(double x) {
    const g = 7.0;
    const c = [
      0.99999999999980993,
      676.5203681218851,
      -1259.1392167224028,
      771.32342877765313,
      -176.61502916214059,
      12.507343278686905,
      -0.13857109526572012,
      9.9843695780195716e-6,
      1.5056327351493116e-7,
    ];
    if (x < 0.5) {
      return math.log(math.pi / math.sin(math.pi * x)) - _logGamma(1 - x);
    }
    final z = x - 1;
    var a = c[0];
    final t = z + g + 0.5;
    for (var i = 1; i < c.length; i++) {
      a += c[i] / (z + i);
    }
    return 0.5 * math.log(2 * math.pi) +
        (z + 0.5) * math.log(t) -
        t +
        math.log(a);
  }

  /// 48-node Gauss-Legendre quadrature mapped onto [0, 1]; the weights sum to
  /// 1. Constants rather than computed: they never change, and deriving them
  /// needs a Legendre root-finder this app has no other use for.
  static const List<double> _nodes = [
    0.0006144963737869658,
    0.003234913866824618,
    0.007937708138586574,
    0.014704203726876364,
    0.0235061484197846,
    0.034306654646722834,
    0.047060431642215184,
    0.06171398986287607,
    0.07820586918780326,
    0.09646689798527869,
    0.11642048374212982,
    0.13798293453809268,
    0.16106381018366805,
    0.1855663016117432,
    0.21138763695801366,
    0.2384195126388835,
    0.2665485476245208,
    0.2956567590046416,
    0.32562205685391965,
    0.3563187563222722,
    0.38761810480265546,
    0.41938882196555416,
    0.4514976503952687,
    0.4838099145185653,
    0.5161900854814346,
    0.5485023496047313,
    0.5806111780344458,
    0.6123818951973445,
    0.6436812436777277,
    0.6743779431460803,
    0.7043432409953584,
    0.7334514523754792,
    0.7615804873611165,
    0.7886123630419863,
    0.8144336983882567,
    0.8389361898163319,
    0.8620170654619073,
    0.8835795162578701,
    0.9035331020147213,
    0.9217941308121967,
    0.938286010137124,
    0.9529395683577848,
    0.9656933453532772,
    0.9764938515802154,
    0.9852957962731237,
    0.9920622918614135,
    0.9967650861331754,
    0.999385503626213,
  ];

  static const List<double> _weights = [
    0.001576673026154921,
    0.0036637769506379252,
    0.00573861728961735,
    0.0077896578614717405,
    0.009808080228678052,
    0.011785380419662005,
    0.013713254854178526,
    0.015583613916399059,
    0.01738861128238521,
    0.019120675532915236,
    0.020772541471732266,
    0.022337280428347123,
    0.023808329246245135,
    0.025179517776927108,
    0.026445094742596712,
    0.02759975184999202,
    0.02863864605020144,
    0.02955741984919768,
    0.03035221958294678,
    0.031019711579946208,
    0.03155709614312688,
    0.03196211929232394,
    0.032233082217974905,
    0.03236884840634181,
    0.03236884840634181,
    0.032233082217974905,
    0.03196211929232394,
    0.03155709614312688,
    0.031019711579946208,
    0.03035221958294678,
    0.02955741984919768,
    0.02863864605020144,
    0.02759975184999202,
    0.026445094742596712,
    0.025179517776927108,
    0.023808329246245135,
    0.022337280428347123,
    0.020772541471732266,
    0.019120675532915236,
    0.01738861128238521,
    0.015583613916399059,
    0.013713254854178526,
    0.011785380419662005,
    0.009808080228678052,
    0.0077896578614717405,
    0.00573861728961735,
    0.0036637769506379252,
    0.001576673026154921,
  ];
}
