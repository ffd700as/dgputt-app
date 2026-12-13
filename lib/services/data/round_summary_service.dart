import 'package:dgputt/models/badge_progress.dart';
import 'package:dgputt/services/data/jyly_range_service.dart';
import 'package:dgputt/services/data/normal_range_service.dart';
import 'package:dgputt/services/data/runsjo_range_service.dart';
import 'package:dgputt/services/data/survival_range_service.dart';
import 'package:dgputt/utils/stats_array.dart';
import 'package:dgputt/utils/stats_keys.dart';

/// How a game's score is built, and therefore how its spread is modelled.
enum ScoreModel {
  /// Score is putts made out of a fixed number taken. The round's spread is
  /// the convolution of one beta-binomial per distance played, which collapses
  /// to a single beta-binomial for a single-distance game.
  made,

  /// Score is the putts *taken* to reach a fixed number of hits (hundred).
  /// Beta-negative-binomial, and lower is better.
  puttsToTarget,

  /// Score is points from a Markov walk whose distance depends on the last
  /// set (jyly). The rule is negative feedback, which makes the game much
  /// quieter than its putt count suggests - see [JylyRangeService].
  markovLadder,

  /// Score is how long the round took on a two-disc ladder (runsjø). A
  /// first-passage walk rather than a count of made putts, with the per-putt
  /// rate integrated over its round-to-round wobble - see
  /// [RunsjoRangeService]. Lower is better.
  ladderLength,

  /// Score is how far up the ladder you got before running out of lives
  /// (survival). An absorbing walk over (distance, lives).
  survivalLadder,

  /// Score is how many putts were made before the first miss (streak).
  /// Nothing is fixed but the stopping rule, so the count is geometric.
  streakLength,

  /// No honest spread can be quoted for this game yet. The summary still
  /// shows the round itself, just without a band to judge it against.
  none,
}

/// One box in the round's breakdown strip - a distance for the multi-distance
/// games, a slice of the round for the single-distance ones.
class RoundBoxInput {
  const RoundBoxInput({
    required this.label,
    required this.hits,
    required this.putts,
    required this.distanceIndex,
    String? semanticLabel,
  }) : semanticLabel = semanticLabel ?? label;

  /// Display label: "7m" by distance. Through the round only the ends are
  /// named - the middle boxes carry an empty label, since numbering every
  /// slice says less than the shape of the row does.
  final String label;

  /// What a screen reader says instead of [label], which is often blank or
  /// positional. Defaults to [label].
  final String semanticLabel;

  final int hits;
  final int putts;

  /// Index on the fixed 0–11 distance ladder this box was putted from - the
  /// baseline its range is drawn from. Every box of a single-distance game
  /// shares one index.
  final int distanceIndex;
}

/// Builds the breakdown boxes for each shape of round.
///
/// A game either walks a set of distances (one box each) or stays at one
/// distance for the whole round (boxes are slices of it) - these cover both,
/// plus hundred's odd shape, where the boxes are quarters of the *hits* and
/// the putts are what vary.
abstract final class RoundBoxes {
  /// Names only the ends of a timeline strip. The middle boxes read as
  /// position rather than as numbers - what matters is whether the round
  /// tailed off, not which slice was which.
  static List<RoundBoxInput> _nameEnds(List<RoundBoxInput> boxes) {
    if (boxes.length < 2) return boxes;
    RoundBoxInput named(RoundBoxInput box, String label) => RoundBoxInput(
      label: label,
      semanticLabel: box.semanticLabel,
      hits: box.hits,
      putts: box.putts,
      distanceIndex: box.distanceIndex,
    );
    return [
      named(boxes.first, 'First'),
      ...boxes.sublist(1, boxes.length - 1),
      named(boxes.last, 'Last'),
    ];
  }

  /// One box per distance actually putted from, in ladder order.
  ///
  /// Reads the distances off the round rather than taking a list, so the
  /// games that pick their stations at setup - or wander between them as you
  /// play, like runsjø - all describe themselves the same way.
  ///
  /// [labels] is the game's own distance list and [firstLadderIndex] says
  /// where it starts on the 0–11 ladder, since not every game's list starts
  /// at the bottom: stormputt's six begin at 1, jyly's long mode at 6. A
  /// distance with no label is skipped rather than mislabelled.
  static List<RoundBoxInput> byLadder({
    required List<int> hitsPerDst,
    required List<int> puttsPerDst,
    required List<String?> labels,
    int firstLadderIndex = 1,
  }) {
    final boxes = <RoundBoxInput>[];
    for (var index = 0; index < puttsPerDst.length; index++) {
      if (puttsPerDst[index] <= 0) continue;
      final labelIndex = index - firstLadderIndex;
      if (labelIndex < 0 || labelIndex >= labels.length) continue;
      final label = labels[labelIndex];
      if (label == null) continue;
      boxes.add(
        RoundBoxInput(
          label: label,
          hits: index < hitsPerDst.length ? hitsPerDst[index] : 0,
          putts: puttsPerDst[index],
          distanceIndex: index,
        ),
      );
    }
    return boxes;
  }

  /// Equal slices of a single-distance round, [setsPerBox] scoring sets to a
  /// box - one set each for twenty's four, two at a time for fifty's five.
  /// Labelled by the putt numbers they cover, so the strip reads as a
  /// timeline of the round.
  static List<RoundBoxInput> slices({
    required List<int> hitsPerSet,
    required List<int> puttsPerSet,
    required int setsPerBox,
    required int distanceIndex,
  }) {
    final boxes = <RoundBoxInput>[];
    var puttsSoFar = 0;
    for (var start = 0; start < hitsPerSet.length; start += setsPerBox) {
      var hits = 0;
      var putts = 0;
      for (
        var i = start;
        i < start + setsPerBox && i < hitsPerSet.length;
        i++
      ) {
        hits += hitsPerSet[i];
        putts += i < puttsPerSet.length ? puttsPerSet[i] : 0;
      }
      boxes.add(
        RoundBoxInput(
          label: '',
          semanticLabel: 'putts ${puttsSoFar + 1} to ${puttsSoFar + putts}',
          hits: hits,
          putts: putts,
          distanceIndex: distanceIndex,
        ),
      );
      puttsSoFar += putts;
    }
    return _nameEnds(boxes);
  }

  /// Quarters of a count-of-putts round: each box holds an equal share of the
  /// [target] hits, and however many putts it actually took to get them.
  ///
  /// The hits are dealt out in order, so every box holds exactly its share;
  /// a set's misses go to whichever box took most of that set's hits, which
  /// keeps the putt totals adding up to the real round. A round of 100 hits
  /// in 103 putts that missed once in the second quarter and twice in the
  /// third reads 25/25, 25/26, 25/27, 25/25.
  static List<RoundBoxInput> targetShares({
    required List<int> hitsPerSet,
    required List<int> puttsPerSet,
    required int distanceIndex,
    required int target,
    int boxCount = 4,
  }) {
    final share = target ~/ boxCount;
    if (share <= 0) return const [];
    final hits = List<int>.filled(boxCount, 0);
    final misses = List<int>.filled(boxCount, 0);
    var made = 0;

    for (var s = 0; s < hitsPerSet.length; s++) {
      final setHits = hitsPerSet[s];
      final setPutts = s < puttsPerSet.length ? puttsPerSet[s] : setHits;
      final dealt = List<int>.filled(boxCount, 0);
      for (var i = 0; i < setHits; i++) {
        final box = (made ~/ share).clamp(0, boxCount - 1);
        hits[box]++;
        dealt[box]++;
        made++;
      }
      var home = (made ~/ share).clamp(0, boxCount - 1);
      if (setHits > 0) {
        home = 0;
        for (var b = 1; b < boxCount; b++) {
          if (dealt[b] > dealt[home]) home = b;
        }
      }
      misses[home] += (setPutts - setHits).clamp(0, setPutts);
    }

    return _nameEnds([
      for (var b = 0; b < boxCount; b++)
        RoundBoxInput(
          label: '',
          semanticLabel: 'hits ${b * share + 1} to ${(b + 1) * share}',
          hits: hits[b],
          putts: hits[b] + misses[b],
          distanceIndex: distanceIndex,
        ),
    ]);
  }
}

/// One box of a finished round, with the band the player normally posts there.
class RoundBox {
  const RoundBox({
    required this.label,
    required this.hits,
    required this.putts,
    required this.normal,
    required this.judgedOnPutts,
    String? semanticLabel,
  }) : semanticLabel = semanticLabel ?? label;

  final String label;

  /// What a screen reader says instead of [label]. See [RoundBoxInput].
  final String semanticLabel;

  /// Putts made in this box. For a [ScoreModel.puttsToTarget] game this is the
  /// fixed target and [putts] is what varied.
  final int hits;

  final int putts;

  /// The player's normal range for this box, or null when their history is
  /// too thin - or the game's scoring too path-dependent - to judge it.
  final NormalRange? normal;

  /// Whether this box is scored by the putts it *took* rather than the putts
  /// it made - true only where [normal] is a putts-to-target band, which is
  /// hundred's quarters and nothing else.
  ///
  /// Deliberately not the round's own scoring direction. Runsjø scores a
  /// round by its length, so lower is better there - but its *boxes* are
  /// still made-out-of-taken, judged against a band over hits. Reading the
  /// round's direction here compared a box's putt count against a band over
  /// its hits, which made every runsjø box look like a bad one.
  final bool judgedOnPutts;

  /// What this box is judged on, matching whatever [normal] is a
  /// distribution over.
  int get value => judgedOnPutts ? putts : hits;

  bool get perfect => !judgedOnPutts && putts > 0 && hits == putts;

  double get percent => putts > 0 ? hits / putts * 100 : 0;

  /// How this box compares with the player's norm. Null when unknown.
  ///
  /// A perfect set lands inside the band - rather than above it - exactly when
  /// the player makes every putt at least 10% of the time, since that is what
  /// puts the 90th percentile at [putts].
  /// Whether a lower [value] is the better one - the same thing as being
  /// judged on putts taken.
  bool get lowerIsBetter => judgedOnPutts;

  RangeVerdict? get verdict => normal?.verdictFor(value);
}

/// Progress through a game's level ladder, driven purely by rounds played.
class GameLevel {
  const GameLevel({
    required this.level,
    required this.rounds,
    required this.levelStart,
    required this.nextLevelAt,
  });

  /// 0-based level, one per threshold of rounds passed. Level 0 is everyone's
  /// starting point and is not yet a level earned - the badges page draws it
  /// grey, and this card counts the rounds toward level 1.
  final int level;

  /// Rounds played of this game, including the one just finished.
  final int rounds;

  /// Round count at which the current level started.
  final int levelStart;

  /// Round count that unlocks the next level; null at the top of the ladder.
  final int? nextLevelAt;

  int? get roundsToNext => nextLevelAt == null ? null : nextLevelAt! - rounds;

  /// 0..1 through the current level.
  double get progress {
    final next = nextLevelAt;
    if (next == null || next <= levelStart) return 1;
    return ((rounds - levelStart) / (next - levelStart)).clamp(0.0, 1.0);
  }
}

/// Progress toward the player's daily putt goal, including the round just
/// finished.
class DailyPuttGoal {
  const DailyPuttGoal({required this.putts, required this.goal});

  final int putts;
  final int goal;

  bool get reached => putts >= goal;

  double get progress => goal <= 0 ? 0 : (putts / goal).clamp(0.0, 1.0);
}

/// Everything the post-round summary shows beyond the round's own score.
class RoundSummary {
  const RoundSummary({
    required this.normal,
    required this.boxes,
    required this.stripTitle,
    required this.level,
    required this.dailyGoal,
    required this.lowerIsBetter,
    this.baselineRounds = 0,
    this.spreadUncalibrated = false,
  });

  /// The band this round's score would normally land in. Null when there
  /// isn't enough history - or no honest model - to say.
  final NormalRange? normal;

  final List<RoundBox> boxes;

  /// Heading over the breakdown strip: "By distance" when the boxes are
  /// distances, "Through the round" when they are slices of one distance.
  final String stripTitle;

  final GameLevel level;

  /// Null when the player has not set a daily putt goal.
  final DailyPuttGoal? dailyGoal;

  /// Whether a lower score is the better one (hundred, runsjø).
  final bool lowerIsBetter;

  /// Rounds of this game inside the comparison window.
  final int baselineRounds;

  /// Whether this game has no calibrated spread at all, as opposed to the
  /// player simply not having played enough yet. Playing more will not
  /// produce a band, so the summary must not promise one.
  final bool spreadUncalibrated;

  /// Whether the band is centred on too little to be taken at face value.
  ///
  /// The width is fine - it comes from the global rho table - but the middle
  /// of it is one or two rounds' worth of guess, so a round can read "below
  /// your usual" when what is really below par is the estimate.
  bool get thinBaseline =>
      normal != null &&
      baselineRounds > 0 &&
      baselineRounds < NormalRangeService.minRoundsForConfidence;
}

/// Builds the post-round summary from the player's stats snapshot.
///
/// The snapshot (`_totalStats/user/{uid}`) must be the one loaded *before* the
/// round was saved, so the round is judged against the player's prior norm
/// rather than against itself. No network reads happen here.
class RoundSummaryService {
  const RoundSummaryService({this.normalRanges = const NormalRangeService()});

  final NormalRangeService normalRanges;

  /// Round counts that unlock levels 2, 3, 4, … The ladder keeps a 1-2-5 shape
  /// past the levels that most players reach, so a level always feels like a
  /// step up rather than a grind.
  static const List<int> levelThresholds = [
    10,
    50,
    100,
    200,
    500,
    1000,
    2000,
    5000,
    10000,
    25000,
  ];

  /// Putts of recent history the "normal range" average is built from.
  /// Reaching this from the current month alone is enough; otherwise earlier
  /// months are folded in one at a time until it's met.
  static const int recentAveragePutts = 300;

  /// How far back to accumulate months before giving up on a "recent"
  /// average and falling back to the player's all-time one instead.
  static const int recentAverageMaxMonths = 6;

  RoundSummary build({
    required Map? stats,
    required String statsKey,
    required List<RoundBoxInput> boxes,
    required String stripTitle,
    required int roundPutts,
    required DateTime date,
    String? levelKeyPrefix,
    ScoreModel model = ScoreModel.made,
    int? target,
    int? ladderLevel,
    int? scoreDistanceIndex,
    int? survivalLives,
    bool survivalRienk = false,
  }) {
    final lowerIsBetter =
        model == ScoreModel.puttsToTarget || model == ScoreModel.ladderLength;
    // The round's direction is not the boxes' direction: runsjø's score is a
    // length, but its boxes are still putts made out of putts taken.
    final boxJudgedOnPutts = model == ScoreModel.puttsToTarget;
    final resolved = _resolveAverageSource(stats, statsKey, date);
    final node = resolved?.node;
    final baselineRounds = resolved?.rounds ?? 0;

    SetBaseline? baselineAt(int distanceIndex, int n) => node == null
        ? null
        : SetBaseline(
            distanceIndex: distanceIndex,
            hits: statsIntAt(node['hitsPerDst'], distanceIndex) ?? 0,
            putts: statsIntAt(node['puttsPerDst'], distanceIndex) ?? 0,
            n: n,
          );

    final resolvedBoxes = [
      for (final box in boxes)
        RoundBox(
          label: box.label,
          semanticLabel: box.semanticLabel,
          hits: box.hits,
          putts: box.putts,
          judgedOnPutts: boxJudgedOnPutts,
          normal: _boxRange(
            box: box,
            baseline: baselineAt(
              box.distanceIndex,
              boxJudgedOnPutts ? box.hits : box.putts,
            ),
            model: model,
          ),
        ),
    ];

    final allTime = _node(stats, ['statsPerGame', statsKey]);
    final roundsPlayed =
        _roundsPlayed(stats, statsKey, levelKeyPrefix, allTime) + 1;

    return RoundSummary(
      normal: _roundRange(
        boxes: boxes,
        baselineAt: baselineAt,
        node: node,
        model: model,
        target: target,
        ladderLevel: ladderLevel,
        scoreDistanceIndex: scoreDistanceIndex,
        survivalLives: survivalLives,
        survivalRienk: survivalRienk,
        stats: stats,
        date: date,
      ),
      boxes: resolvedBoxes,
      stripTitle: stripTitle,
      level: levelFor(roundsPlayed),
      dailyGoal: _dailyGoal(stats, date, roundPutts),
      lowerIsBetter: lowerIsBetter,
      baselineRounds: baselineRounds,
      spreadUncalibrated: model == ScoreModel.none,
    );
  }

  /// The band for one box.
  ///
  /// For the distance boxes this asks the plain question a player asks: you
  /// took these putts from this distance, is that many made normal for you
  /// there? Same beta-binomial as stormputt, with the box's own putt count as
  /// N - which for jyly varies box to box, since the rule decides how long
  /// you stay.
  ///
  /// The walking games qualify that a little. How many putts a distance gets
  /// is itself an outcome there, and it correlates with how they went: on
  /// jyly you only stay at index d by making exactly d-1 again (about 4
  /// points at 9m, measured over 200k simulated rounds), and on runsjø more
  /// directly, since you stay on a rung *because* you are missing on it. Both
  /// are small against a band ~15 points wide at ten putts, and a box that
  /// answers the question slightly imprecisely beats one that stays grey.
  NormalRange? _boxRange({
    required RoundBoxInput box,
    required SetBaseline? baseline,
    required ScoreModel model,
  }) {
    if (baseline == null || model == ScoreModel.none) return null;
    if (model == ScoreModel.puttsToTarget) {
      return normalRanges.forTarget(baseline: baseline, target: box.hits);
    }
    return normalRanges.forSet(baseline);
  }

  /// The band for the round as a whole.
  ///
  /// For a made-putts game this convolves one beta-binomial per *distance*
  /// played - not per box. That distinction matters: a single-distance game's
  /// boxes are arbitrary slices of one continuous run of putts, and treating
  /// them as independent would understate the spread. Grouping by distance
  /// first collapses twenty and fifty to the single N=20 / N=50 beta-binomial
  /// the model was validated on, while stormputt and frøysa still combine
  /// their genuinely separate stations.
  NormalRange? _roundRange({
    required List<RoundBoxInput> boxes,
    required SetBaseline? Function(int, int) baselineAt,
    required Map? node,
    required ScoreModel model,
    required int? target,
    required int? ladderLevel,
    required int? scoreDistanceIndex,
    required int? survivalLives,
    required bool survivalRienk,
    required Map? stats,
    required DateTime date,
  }) {
    switch (model) {
      case ScoreModel.none:
        return null;
      case ScoreModel.survivalLadder:
        // Survival reads its rates from every game the player has played,
        // not from its own record - staying on a rung until you make one
        // censors that record downward and pins it at zero on the rung you
        // died on. See [PlayerDistanceCurve].
        if (survivalLives == null) return null;
        return const SurvivalRangeService().forRound(
          stats: stats,
          date: date,
          lives: survivalLives,
          rienk: survivalRienk,
        );
      case ScoreModel.streakLength:
        // No boxes to read the distance off - streak plays one distance the
        // whole way and shows no strip, so the caller names it.
        if (scoreDistanceIndex == null) return null;
        final baseline = baselineAt(scoreDistanceIndex, 1);
        if (baseline == null) return null;
        return normalRanges.forStreak(baseline);
      case ScoreModel.ladderLength:
        // The ladder model wants one make rate for the whole round rather
        // than a per-distance one: the walk mixes distances by construction,
        // and that is what its parameters were fitted against.
        if (ladderLevel == null || node == null) return null;
        return const RunsjoRangeService().forRound(
          level: ladderLevel,
          hits: _int(node['hits']) ?? 0,
          putts: _int(node['putts']) ?? 0,
          rounds: _int(node['rounds']) ?? 0,
        );
      case ScoreModel.markovLadder:
        if (node == null) return null;
        return const JylyRangeService().forRound(
          hitsPerDst: statsIntList(node['hitsPerDst']),
          puttsPerDst: statsIntList(node['puttsPerDst']),
          rounds: _int(node['rounds']) ?? 0,
        );
      case ScoreModel.puttsToTarget:
        if (target == null || boxes.isEmpty) return null;
        final baseline = baselineAt(boxes.first.distanceIndex, target);
        if (baseline == null) return null;
        return normalRanges.forTarget(baseline: baseline, target: target);
      case ScoreModel.made:
        final puttsByDistance = <int, int>{};
        for (final box in boxes) {
          puttsByDistance[box.distanceIndex] =
              (puttsByDistance[box.distanceIndex] ?? 0) + box.putts;
        }
        final baselines = <SetBaseline>[];
        for (final entry in puttsByDistance.entries) {
          final baseline = baselineAt(entry.key, entry.value);
          if (baseline == null) return null;
          baselines.add(baseline);
        }
        return normalRanges.forSets(baselines);
    }
  }

  /// Rounds of this game played before today's, counting every variant of it.
  ///
  /// The per-game stats are keyed by distance or setup (`twenty3`,
  /// `shuffle018`, `survival3r`), but a level belongs to the game as a whole,
  /// so this sums the variants rather than levelling each setup separately.
  /// [statsKeyIsVariantOf] is what decides which keys are this game - and what
  /// keeps `jyly` from swallowing `jylylong`.
  int _roundsPlayed(
    Map? stats,
    String statsKey,
    String? levelKeyPrefix,
    Map? allTime,
  ) {
    final prefix = levelKeyPrefix;
    if (prefix == null) return _int(allTime?['rounds']) ?? 0;
    final perGame = _node(stats, ['statsPerGame']);
    if (perGame == null) return _int(allTime?['rounds']) ?? 0;
    var rounds = 0;
    for (final entry in perGame.entries) {
      final key = entry.key;
      if (key is! String || !statsKeyIsVariantOf(key, prefix)) continue;
      final node = entry.value;
      if (node is Map) rounds += _int(node['rounds']) ?? 0;
    }
    return rounds;
  }

  /// The level ladder position for a player [rounds] rounds into a game.
  ///
  /// The walk itself is [BadgeProgress]'s, so the level shown after a round and
  /// the level on the badges page are the same reading of the same ladder.
  static GameLevel levelFor(int rounds) {
    final position = BadgeProgress.on(levelThresholds, rounds);
    return GameLevel(
      level: position.level,
      rounds: rounds,
      levelStart: position.levelStart,
      nextLevelAt: position.nextLevelAt,
    );
  }

  /// The stats node the "recent average" (and, from the same node, the
  /// per-box averages) is read from.
  ///
  /// Walks backward from the round's month, folding in one more calendar
  /// month at a time until the accumulated putts reach [recentAveragePutts]
  /// or [recentAverageMaxMonths] runs out - then uses whatever it gathered,
  /// down to a single round.
  ///
  /// There is deliberately no all-time fallback. A band is only worth
  /// showing if it describes the player as they are now, and a lifetime
  /// average of someone who has improved describes a player who no longer
  /// exists. A thin window makes the *centre* uncertain, not the width: the
  /// spread comes from the global rho table either way. That uncertainty is
  /// reported rather than papered over - see [RoundSummary.thinBaseline].
  ///
  /// Null only when the last six months hold nothing at all, which is also
  /// the honest answer for a first-ever round.
  _AverageSource? _resolveAverageSource(
    Map? stats,
    String statsKey,
    DateTime date,
  ) {
    if (stats == null) return null;

    final monthNodes = <Map>[];
    var cumulativePutts = 0;
    for (var i = 0; i < recentAverageMaxMonths; i++) {
      final monthDate = DateTime(date.year, date.month - i);
      final node = _node(stats, [
        '${monthDate.year}',
        '${monthDate.month}',
        'statsPerGame',
        statsKey,
      ]);
      if (node != null) {
        monthNodes.add(node);
        cumulativePutts += _int(node['putts']) ?? 0;
      }
      if (cumulativePutts >= recentAveragePutts) break;
    }
    if (monthNodes.isEmpty) return null;

    final summed = _sumNodes(monthNodes);
    final rounds = summed['rounds'] as int;
    if (rounds <= 0) return null;
    return _AverageSource(node: summed, rounds: rounds);
  }

  /// Sums hits/putts, overall and per distance, across several months' nodes
  /// into one node shaped like a single period's.
  Map<String, dynamic> _sumNodes(List<Map> nodes) {
    var hits = 0;
    var putts = 0;
    var rounds = 0;
    final hitsPerDst = List<int>.filled(12, 0);
    final puttsPerDst = List<int>.filled(12, 0);
    for (final node in nodes) {
      hits += _int(node['hits']) ?? 0;
      putts += _int(node['putts']) ?? 0;
      rounds += _int(node['rounds']) ?? 0;
      for (var i = 0; i < 12; i++) {
        hitsPerDst[i] += statsIntAt(node['hitsPerDst'], i) ?? 0;
        puttsPerDst[i] += statsIntAt(node['puttsPerDst'], i) ?? 0;
      }
    }
    return <String, dynamic>{
      'hits': hits,
      'putts': putts,
      'rounds': rounds,
      'hitsPerDst': hitsPerDst,
      'puttsPerDst': puttsPerDst,
    };
  }

  /// The daily putt goal with this round's putts already counted, since the
  /// snapshot predates the save.
  DailyPuttGoal? _dailyGoal(Map? stats, DateTime date, int roundPutts) {
    final goal = _int(_node(stats, ['goals', 'day'])?['goal']) ?? 0;
    if (goal <= 0) return null;
    final day = _node(stats, ['${date.year}', '${date.month}', '${date.day}']);
    return DailyPuttGoal(
      putts: (_int(day?['putts']) ?? 0) + roundPutts,
      goal: goal,
    );
  }

  /// Walk [root] down [path], returning the map at the end or null.
  Map? _node(Map? root, List<String> path) {
    dynamic current = root;
    for (final key in path) {
      if (current is Map && current[key] != null) {
        current = current[key];
      } else {
        return null;
      }
    }
    return current is Map ? current : null;
  }

  int? _int(dynamic value) => value is num ? value.toInt() : null;
}

/// The resolved stats node [RoundSummaryService] builds the normal range
/// from, and whether it's the player's all-time node rather than a recent
/// window (which pairs with a wider rho - see [NormalRangeService.rhoFor]).
class _AverageSource {
  const _AverageSource({required this.node, required this.rounds});

  final Map node;

  /// Rounds of this game inside the window, for the thin-baseline warning.
  final int rounds;
}
