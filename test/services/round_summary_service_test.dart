import 'package:dgputt/services/data/normal_range_service.dart';
import 'package:dgputt/services/data/round_summary_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const service = RoundSummaryService();
  const normalRanges = NormalRangeService();

  // Fixed reference date so the year/month/day nodes are deterministic.
  final date = DateTime(2026, 8, 3);
  const stormputtLabels = ['5m', '6m', '7m', '8m', '9m', '10m'];
  const stormputtRates = [0.95, 0.90, 0.82, 0.72, 0.62, 0.50];

  /// A `statsPerGame/{key}`-shaped node for [rounds] stormputt-style rounds
  /// at the given per-station rates (stations sit at ladder indices 1–6).
  Map<String, dynamic> stormputtNode({
    required int rounds,
    List<double> rates = stormputtRates,
  }) {
    final hits = List<int>.filled(12, 0);
    final putts = List<int>.filled(12, 0);
    for (var i = 0; i < rates.length; i++) {
      putts[i + 1] = rounds * 6;
      hits[i + 1] = (rounds * 6 * rates[i]).round();
    }
    return {
      'rounds': rounds,
      'putts': rounds * 6 * rates.length,
      'hitsPerDst': hits,
      'puttsPerDst': putts,
    };
  }

  /// A node for a single-distance game: [putts] taken from [index] at [rate].
  Map<String, dynamic> singleDistanceNode({
    required int index,
    required int putts,
    required double rate,
    int rounds = 20,
  }) {
    final hitsPerDst = List<int>.filled(12, 0);
    final puttsPerDst = List<int>.filled(12, 0);
    puttsPerDst[index] = putts;
    hitsPerDst[index] = (putts * rate).round();
    return {
      'rounds': rounds,
      'putts': putts,
      'hitsPerDst': hitsPerDst,
      'puttsPerDst': puttsPerDst,
    };
  }

  /// Build a `_totalStats/user/{uid}`-shaped map. [monthsAgo] keys are months
  /// back from [date] (0 = this month), each mapped to that month's node for
  /// [statsKey].
  Map<String, dynamic> stats({
    Map<String, dynamic>? allTime,
    Map<int, Map<String, dynamic>>? monthsAgo,
    String statsKey = 'stormputt',
    Map<String, Map<String, dynamic>>? perGame,
    int? dayGoal,
    int dayPutts = 0,
    Map<String, dynamic>? advancedGameStats,
  }) {
    final result = <String, dynamic>{
      if (allTime != null || perGame != null)
        'statsPerGame': {if (allTime != null) statsKey: allTime, ...?perGame},
      if (advancedGameStats != null) 'advancedGameStats': advancedGameStats,
      if (dayGoal != null)
        'goals': {
          'day': {'goal': dayGoal},
        },
    };
    Map<String, dynamic> yearOf(int year) =>
        result.putIfAbsent('$year', () => <String, dynamic>{})
            as Map<String, dynamic>;

    monthsAgo?.forEach((back, node) {
      final monthDate = DateTime(date.year, date.month - back);
      final yearMap = yearOf(monthDate.year);
      final monthMap =
          (yearMap['${monthDate.month}'] as Map<String, dynamic>?) ?? {};
      monthMap['statsPerGame'] = {statsKey: node};
      yearMap['${monthDate.month}'] = monthMap;
    });

    final thisYear = yearOf(date.year);
    final thisMonth =
        (thisYear['${date.month}'] as Map<String, dynamic>?) ?? {};
    thisMonth['${date.day}'] = {'putts': dayPutts};
    thisYear['${date.month}'] = thisMonth;
    return result;
  }

  List<RoundBoxInput> stormputtBoxes(List<int> hits) => RoundBoxes.byLadder(
    hitsPerDst: hits,
    puttsPerDst: [0, 6, 6, 6, 6, 6, 6, 0, 0, 0, 0, 0],
    labels: stormputtLabels,
  );

  RoundSummary build({
    Map? source,
    required List<RoundBoxInput> boxes,
    String statsKey = 'stormputt',
    String stripTitle = 'By distance',
    int roundPutts = 36,
    String? levelKeyPrefix,
    ScoreModel model = ScoreModel.made,
    int? target,
    int? ladderLevel,
    int? scoreDistanceIndex,
    int? survivalLives,
    bool survivalRienk = false,
  }) => service.build(
    stats: source,
    statsKey: statsKey,
    boxes: boxes,
    stripTitle: stripTitle,
    roundPutts: roundPutts,
    levelKeyPrefix: levelKeyPrefix,
    model: model,
    target: target,
    ladderLevel: ladderLevel,
    scoreDistanceIndex: scoreDistanceIndex,
    survivalLives: survivalLives,
    survivalRienk: survivalRienk,
    date: date,
  );

  group('single-distance rounds collapse to one beta-binomial', () {
    // The whole point of grouping by distance rather than by box: twenty's
    // four sets are slices of one continuous run of putts, so the round must
    // land on the N=20 band the model was validated on - not the much
    // narrower convolution of four independent 5-putt sets.
    test('twenty matches the published N=20 vector', () {
      final node = singleDistanceNode(index: 3, putts: 400, rate: 0.55);
      final summary = build(
        source: stats(statsKey: 'twenty3', monthsAgo: {0: node}),
        statsKey: 'twenty3',
        boxes: RoundBoxes.slices(
          hitsPerSet: const [3, 3, 3, 2],
          puttsPerSet: const [5, 5, 5, 5],
          setsPerBox: 1,
          distanceIndex: 3,
        ),
        stripTitle: 'Through the round',
        roundPutts: 20,
      );
      // p = 0.55 at ladder index 3 resolves rho = 0.0195 -> [8, 14].
      expect(summary.normal!.low, 8);
      expect(summary.normal!.high, 14);
      expect(summary.boxes, hasLength(4));
      // Only the ends are named; the middle boxes read as position.
      expect(summary.boxes.map((b) => b.label), ['First', '', '', 'Last']);
      // A screen reader still gets the real span.
      expect(summary.boxes.first.semanticLabel, 'putts 1 to 5');
      expect(summary.boxes.last.semanticLabel, 'putts 16 to 20');
    });

    test('fifty matches the published N=50 vector', () {
      final node = singleDistanceNode(index: 3, putts: 1000, rate: 0.70);
      final summary = build(
        source: stats(statsKey: 'fifty3', monthsAgo: {0: node}),
        statsKey: 'fifty3',
        boxes: RoundBoxes.slices(
          hitsPerSet: List<int>.filled(10, 4),
          puttsPerSet: List<int>.filled(10, 5),
          setsPerBox: 2,
          distanceIndex: 3,
        ),
        stripTitle: 'Through the round',
        roundPutts: 50,
      );
      // p = 0.70 at ladder index 3 resolves rho = 0.0194 -> [29, 41].
      expect(summary.normal!.low, 29);
      expect(summary.normal!.high, 41);
    });

    test('fifty pairs its ten sets into five boxes of ten putts', () {
      final boxes = RoundBoxes.slices(
        hitsPerSet: const [5, 4, 3, 5, 4, 4, 2, 5, 3, 4],
        puttsPerSet: List<int>.filled(10, 5),
        setsPerBox: 2,
        distanceIndex: 3,
      );
      expect(boxes.map((b) => b.label), ['First', '', '', '', 'Last']);
      expect(boxes.map((b) => b.semanticLabel), [
        'putts 1 to 10',
        'putts 11 to 20',
        'putts 21 to 30',
        'putts 31 to 40',
        'putts 41 to 50',
      ]);
      expect(boxes.map((b) => b.hits), [9, 8, 8, 7, 7]);
      expect(boxes.every((b) => b.putts == 10), isTrue);
    });
  });

  group('hundred', () {
    // 100 hits in 103 putts: one miss during the second quarter, two during
    // the third. Sets of five until the score passes 95, then single putts.
    final hitsPerSet = [
      ...List<int>.filled(5, 5), // 25 hits
      4, // one miss
      ...List<int>.filled(4, 5),
      3, // two misses
      ...List<int>.filled(9, 5),
      1, 1, 1, // single putts to finish
    ];
    final puttsPerSet = [...List<int>.filled(20, 5), 1, 1, 1];

    test('splits into four boxes of 25 hits, putts where they were spent', () {
      final boxes = RoundBoxes.targetShares(
        hitsPerSet: hitsPerSet,
        puttsPerSet: puttsPerSet,
        distanceIndex: 3,
        target: 100,
      );
      expect(boxes.map((b) => '${b.hits}/${b.putts}'), [
        '25/25',
        '25/26',
        '25/27',
        '25/25',
      ]);
      expect(boxes.map((b) => b.label), ['First', '', '', 'Last']);
      expect(boxes.first.semanticLabel, 'hits 1 to 25');
      expect(boxes.last.semanticLabel, 'hits 76 to 100');
      // Every putt of the real round is accounted for exactly once.
      expect(boxes.fold<int>(0, (sum, b) => sum + b.putts), 103);
      expect(boxes.fold<int>(0, (sum, b) => sum + b.hits), 100);
    });

    test('is scored on putts taken, so lower is better', () {
      final node = singleDistanceNode(index: 3, putts: 1000, rate: 0.70);
      final summary = build(
        source: stats(statsKey: 'hundred3', monthsAgo: {0: node}),
        statsKey: 'hundred3',
        boxes: RoundBoxes.targetShares(
          hitsPerSet: hitsPerSet,
          puttsPerSet: puttsPerSet,
          distanceIndex: 3,
          target: 100,
        ),
        stripTitle: 'Through the round',
        roundPutts: 103,
        model: ScoreModel.puttsToTarget,
        target: 100,
      );

      expect(summary.lowerIsBetter, isTrue);
      expect(summary.boxes.every((b) => b.lowerIsBetter), isTrue);
      // A 70% putter needs about 143 putts for 100 hits, so 103 is well under.
      expect(summary.normal!.expected, closeTo(144, 2));
      expect(summary.normal!.verdictFor(103), RangeVerdict.below);
      // Boxes are judged on their putts, not their (fixed) hits.
      expect(summary.boxes.first.value, 25);
      // A count-of-putts box is never "perfect" - there is no ceiling to hit.
      expect(summary.boxes.every((b) => !b.perfect), isTrue);
    });
  });

  group('streak', () {
    test('bands the run length, with no boxes to break it into', () {
      final hitsPerDst = List<int>.filled(12, 0);
      final puttsPerDst = List<int>.filled(12, 0);
      puttsPerDst[3] = 500;
      hitsPerDst[3] = 450; // a 90% putter at this distance
      final node = {
        'rounds': 30,
        'hits': 450,
        'putts': 500,
        'hitsPerDst': hitsPerDst,
        'puttsPerDst': puttsPerDst,
      };
      final summary = build(
        source: stats(statsKey: 'streak3', monthsAgo: {0: node}),
        statsKey: 'streak3',
        boxes: const [],
        stripTitle: '',
        roundPutts: 12,
        levelKeyPrefix: 'streak',
        model: ScoreModel.streakLength,
        scoreDistanceIndex: 3,
      );
      expect(summary.boxes, isEmpty);
      expect(summary.lowerIsBetter, isFalse);
      // A 90% putter averages about nine in a row before a miss, and the
      // wobble stretches that upward.
      expect(summary.normal!.expected, greaterThan(8));
      expect(summary.normal!.low, lessThan(summary.normal!.high));
      // Missing the very first putt is a real outcome, so the floor is zero.
      expect(summary.normal!.low, greaterThanOrEqualTo(0));
    });

    test('is the game average, with the shared spread over it', () {
      // A player whose streak history is 30 runs of nine-then-a-miss: 270
      // made from 300 taken, so the game average is 90%.
      const streak = 9;
      const rounds = 30;
      const index = 3;
      final hitsPerDst = List<int>.filled(12, 0);
      final puttsPerDst = List<int>.filled(12, 0);
      hitsPerDst[index] = streak * rounds;
      puttsPerDst[index] = (streak + 1) * rounds;
      final summary = build(
        source: stats(
          statsKey: 'streak$index',
          monthsAgo: {
            0: {
              'rounds': rounds,
              'hits': streak * rounds,
              'putts': (streak + 1) * rounds,
              'hitsPerDst': hitsPerDst,
              'puttsPerDst': puttsPerDst,
            },
          },
        ),
        statsKey: 'streak$index',
        boxes: const [],
        stripTitle: '',
        roundPutts: streak + 1,
        model: ScoreModel.streakLength,
        scoreDistanceIndex: index,
      );

      // Rebuild it the long way: the game's own average percentage, the
      // spread straight off the shared table, and the percentile band over
      // the two. Nothing else may enter.
      const rate = (streak * rounds) / ((streak + 1) * rounds); // 0.90
      final rho = NormalRangeService.rhoFor(distanceIndex: index, rate: rate);
      final expected = NormalRangeService.rangeOf(
        NormalRangeService.streakLength(rate: rate, rho: rho),
      );
      expect(summary.normal!.high, expected.high);
      expect(summary.normal!.expected, closeTo(expected.expected, 1e-9));
      // The band is floored at one so a duck reads as below usual rather
      // than as the lower end of it.
      expect(summary.normal!.low, expected.low < 1 ? 1 : expected.low);
      expect(summary.normal!.verdictFor(0), RangeVerdict.below);
    });

    test('a stronger record bands higher', () {
      RoundSummary at(int streak) {
        const rounds = 30;
        const index = 3;
        final hitsPerDst = List<int>.filled(12, 0);
        final puttsPerDst = List<int>.filled(12, 0);
        hitsPerDst[index] = streak * rounds;
        puttsPerDst[index] = (streak + 1) * rounds;
        return build(
          source: stats(
            statsKey: 'streak$index',
            monthsAgo: {
              0: {
                'rounds': rounds,
                'hits': streak * rounds,
                'putts': (streak + 1) * rounds,
                'hitsPerDst': hitsPerDst,
                'puttsPerDst': puttsPerDst,
              },
            },
          ),
          statsKey: 'streak$index',
          boxes: const [],
          stripTitle: '',
          roundPutts: streak + 1,
          model: ScoreModel.streakLength,
          scoreDistanceIndex: index,
        );
      }

      expect(at(14).normal!.high, greaterThan(at(4).normal!.high));
      expect(at(14).normal!.expected, greaterThan(at(4).normal!.expected));
    });

    test('no band without a distance to read the rate from', () {
      final summary = build(
        source: stats(
          statsKey: 'streak3',
          monthsAgo: {0: stormputtNode(rounds: 5)},
        ),
        statsKey: 'streak3',
        boxes: const [],
        stripTitle: '',
        roundPutts: 12,
        model: ScoreModel.streakLength,
      );
      expect(summary.normal, isNull);
    });
  });

  group('path-dependent games', () {
    test('jyly bands its points off the distance-rule walk', () {
      // A player sitting on the population curve across 5-10m.
      const rates = [0.830, 0.768, 0.712, 0.632, 0.503, 0.413];
      final hitsPerDst = List<int>.filled(12, 0);
      final puttsPerDst = List<int>.filled(12, 0);
      for (var i = 0; i < 6; i++) {
        puttsPerDst[i + 1] = 1000;
        hitsPerDst[i + 1] = (1000 * rates[i]).round();
      }
      final node = {
        'rounds': 40,
        'putts': 6000,
        'hits': 3858,
        'hitsPerDst': hitsPerDst,
        'puttsPerDst': puttsPerDst,
      };
      final summary = build(
        source: stats(statsKey: 'jyly', monthsAgo: {0: node}),
        statsKey: 'jyly',
        boxes: stormputtBoxes(const [0, 6, 5, 5, 4, 4, 3, 0, 0, 0, 0, 0]),
        roundPutts: 100,
        model: ScoreModel.markovLadder,
      );
      // Points, not hits - the number the summary actually shows.
      expect(summary.normal!.expected, closeTo(471.8, 2));
      expect(summary.normal!.low, closeTo(390, 4));
      expect(summary.normal!.high, closeTo(555, 4));
      // Each distance box asks the plain question: you took these putts from
      // here, is that many made normal for you?
      expect(summary.boxes.every((b) => b.normal != null), isTrue);
      final sixMetre = summary.boxes[1];
      expect(sixMetre.label, '6m');
      expect(sixMetre.normal!.low, lessThan(sixMetre.normal!.high));
    });

    test('jyly long mode gets no band, being off the fitted curve', () {
      final hitsPerDst = List<int>.filled(12, 0);
      final puttsPerDst = List<int>.filled(12, 0);
      for (var i = 6; i <= 11; i++) {
        puttsPerDst[i] = 1000;
        hitsPerDst[i] = 400;
      }
      final node = {
        'rounds': 40,
        'putts': 6000,
        'hits': 2400,
        'hitsPerDst': hitsPerDst,
        'puttsPerDst': puttsPerDst,
      };
      // Long mode plays ladder 6-11, so its boxes sit there too.
      final roundHits = List<int>.filled(12, 0);
      final roundPuttsPerDst = List<int>.filled(12, 0);
      for (var i = 6; i <= 11; i++) {
        roundPuttsPerDst[i] = 15;
        roundHits[i] = 6;
      }
      final summary = build(
        source: stats(statsKey: 'jylylong', monthsAgo: {0: node}),
        statsKey: 'jylylong',
        boxes: RoundBoxes.byLadder(
          hitsPerDst: roundHits,
          puttsPerDst: roundPuttsPerDst,
          labels: const ['10m', '11m', '12m', '13m', '14m', '15m'],
          firstLadderIndex: 6,
        ),
        roundPutts: 100,
        model: ScoreModel.markovLadder,
      );
      // No round-level band off the fitted curve, but the distance boxes are
      // still judged on the player's own record at each distance.
      expect(summary.normal, isNull);
      expect(summary.boxes.every((b) => b.normal != null), isTrue);
    });

    test('runsjø bands its round length off the ladder walk', () {
      // A level-0 ladder at the population rate: 5 net advances, both-made
      // advances, two putts a station.
      final node = {
        'rounds': 40,
        'hits': 8313,
        'putts': 10000,
        'hitsPerDst': List<int>.filled(12, 400),
        'puttsPerDst': List<int>.filled(12, 500),
      };
      final summary = build(
        source: stats(statsKey: 'runsjo0', monthsAgo: {0: node}),
        statsKey: 'runsjo0',
        boxes: stormputtBoxes(const [0, 6, 5, 5, 4, 4, 3, 0, 0, 0, 0, 0]),
        roundPutts: 12,
        model: ScoreModel.ladderLength,
        ladderLevel: 0,
      );
      expect(summary.lowerIsBetter, isTrue);
      // Ten putts is the floor - five stations of two - and the cap the roof.
      expect(summary.normal!.low, greaterThanOrEqualTo(10));
      expect(summary.normal!.high, lessThanOrEqualTo(100));
      expect(summary.normal!.low, lessThan(summary.normal!.high));
      // The round-length band is its own model, but each distance box is
      // still judged on the player's record at that distance.
      expect(summary.boxes.every((b) => b.normal != null), isTrue);
      expect(summary.boxes, hasLength(6));
    });

    test(
      'runsjø boxes are judged on hits made, not on the round direction',
      () {
        // Runsjø scores a round by its length, so lower is better there. Its
        // boxes are not: they are putts made out of putts taken, and reading
        // the round's direction here compared a box's putt count against a
        // band over its hits, so every box came out looking bad. A 5-of-6 must
        // never read as a poor set.
        final hitsPerDst = List<int>.filled(12, 0);
        final puttsPerDst = List<int>.filled(12, 0);
        for (var i = 1; i <= 6; i++) {
          puttsPerDst[i] = 600;
          hitsPerDst[i] = 420; // a 70% putter
        }
        final node = {
          'rounds': 40,
          'hits': 2520,
          'putts': 3600,
          'hitsPerDst': hitsPerDst,
          'puttsPerDst': puttsPerDst,
        };
        final summary = build(
          source: stats(statsKey: 'runsjo0', monthsAgo: {0: node}),
          statsKey: 'runsjo0',
          boxes: const [
            RoundBoxInput(label: '5m', hits: 5, putts: 6, distanceIndex: 1),
            RoundBoxInput(label: '6m', hits: 6, putts: 6, distanceIndex: 2),
            RoundBoxInput(label: '7m', hits: 1, putts: 6, distanceIndex: 3),
          ],
          roundPutts: 36,
          model: ScoreModel.ladderLength,
          ladderLevel: 0,
        );

        final strong = summary.boxes[0];
        expect(strong.judgedOnPutts, isFalse);
        expect(strong.value, 5); // hits, not the 6 putts taken
        // The band must be over hits out of the six putts actually taken.
        expect(strong.normal!.high, lessThanOrEqualTo(6));
        expect(strong.verdict, isNot(RangeVerdict.below));

        // A clean sweep still stars, and a bad set still reads as one.
        expect(summary.boxes[1].perfect, isTrue);
        expect(summary.boxes[2].verdict, RangeVerdict.below);
      },
    );

    test('runsjø long ladders are banded too, now the cap is modelled', () {
      final node = {
        'rounds': 40,
        'hits': 7000,
        'putts': 10000,
        'hitsPerDst': List<int>.filled(12, 400),
        'puttsPerDst': List<int>.filled(12, 500),
      };
      RoundSummary at(int level) => build(
        source: stats(statsKey: 'runsjo$level', monthsAgo: {0: node}),
        statsKey: 'runsjo$level',
        boxes: stormputtBoxes(const [0, 6, 5, 5, 4, 4, 3, 0, 0, 0, 0, 0]),
        roundPutts: 92,
        model: ScoreModel.ladderLength,
        ladderLevel: level,
      );

      final short = at(0);
      final long = at(3);
      expect(long.normal, isNotNull);
      // Eleven net advances against five, so a long ladder runs longer.
      expect(long.normal!.expected, greaterThan(short.normal!.expected));
      // A round that runs out of putts scores 100 and is counted, so nothing
      // can be banded past the cap.
      expect(long.normal!.high, lessThanOrEqualTo(100));
    });
  });

  group('recent-average window', () {
    test('this month alone is used once it reaches 300 putts on its own', () {
      final thisMonth = stormputtNode(rounds: 9); // 324 putts
      final decoy = stormputtNode(
        rounds: 50,
        rates: const [0.1, 0.1, 0.1, 0.1, 0.1, 0.1],
      );
      final summary = build(
        source: stats(allTime: decoy, monthsAgo: {0: thisMonth}),
        boxes: stormputtBoxes(const [0, 6, 5, 5, 4, 4, 3, 0, 0, 0, 0, 0]),
      );
      final expected = normalRanges.forSets([
        for (var i = 1; i <= 6; i++)
          SetBaseline(
            distanceIndex: i,
            hits: (thisMonth['hitsPerDst'] as List<int>)[i],
            putts: (thisMonth['puttsPerDst'] as List<int>)[i],
            n: 6,
          ),
      ])!;
      expect(summary.normal!.low, expected.low);
      expect(summary.normal!.high, expected.high);
    });

    test('uses a short window as-is rather than reaching for all-time', () {
      // Six months holding six rounds between them, against a very different
      // lifetime record that must not be consulted.
      final months = {for (var i = 0; i < 6; i++) i: stormputtNode(rounds: 1)};
      final decoy = stormputtNode(
        rounds: 500,
        rates: const [0.2, 0.2, 0.2, 0.2, 0.2, 0.2],
      );
      final summary = build(
        source: stats(allTime: decoy, monthsAgo: months),
        boxes: stormputtBoxes(const [0, 6, 5, 5, 4, 4, 3, 0, 0, 0, 0, 0]),
      );
      final window = stormputtNode(rounds: 6);
      final expected = normalRanges.forSets([
        for (var i = 1; i <= 6; i++)
          SetBaseline(
            distanceIndex: i,
            hits: (window['hitsPerDst'] as List<int>)[i],
            putts: (window['puttsPerDst'] as List<int>)[i],
            n: 6,
          ),
      ])!;
      expect(summary.normal!.low, expected.low);
      expect(summary.normal!.high, expected.high);
      expect(summary.baselineRounds, 6);
      expect(summary.thinBaseline, isFalse);
    });

    test('a box is grey only when that distance has no history at all', () {
      // One earlier round of six putts a station, against a round that spent
      // far longer at 5m than the window holds - every box still bands.
      final thisRound = [0, 30, 6, 6, 6, 6, 6, 0, 0, 0, 0, 0];
      final summary = build(
        source: stats(monthsAgo: {0: stormputtNode(rounds: 1)}),
        boxes: RoundBoxes.byLadder(
          hitsPerDst: const [0, 20, 5, 5, 4, 4, 3, 0, 0, 0, 0, 0],
          puttsPerDst: thisRound,
          labels: stormputtLabels,
        ),
      );
      expect(summary.boxes, hasLength(6));
      expect(summary.boxes.every((b) => b.normal != null), isTrue);
    });

    test('a distance never putted from in the window stays grey', () {
      // The window holds ladder 1-6; this round adds 7m, which has nothing
      // behind it.
      final summary = build(
        source: stats(monthsAgo: {0: stormputtNode(rounds: 4)}),
        boxes: RoundBoxes.byLadder(
          hitsPerDst: const [0, 6, 5, 5, 4, 4, 3, 2, 0, 0, 0, 0],
          puttsPerDst: const [0, 6, 6, 6, 6, 6, 6, 6, 0, 0, 0, 0],
          labels: const ['5m', '6m', '7m', '8m', '9m', '10m', '11m'],
        ),
      );
      expect(summary.boxes, hasLength(7));
      expect(summary.boxes.take(6).every((b) => b.normal != null), isTrue);
      expect(summary.boxes.last.normal, isNull);
    });

    test('a single earlier round still centres a band, flagged as thin', () {
      final summary = build(
        source: stats(monthsAgo: {0: stormputtNode(rounds: 1)}),
        boxes: stormputtBoxes(const [0, 6, 5, 5, 4, 4, 3, 0, 0, 0, 0, 0]),
      );
      expect(summary.normal, isNotNull);
      expect(summary.baselineRounds, 1);
      expect(summary.thinBaseline, isTrue);
    });

    test('three rounds is enough to stop flagging it', () {
      final summary = build(
        source: stats(monthsAgo: {0: stormputtNode(rounds: 3)}),
        boxes: stormputtBoxes(const [0, 6, 5, 5, 4, 4, 3, 0, 0, 0, 0, 0]),
      );
      expect(summary.thinBaseline, isFalse);
    });

    test('nothing in the last six months means no band, not an old one', () {
      // A lifetime record exists, but the window is empty - a band drawn on
      // it would describe a player who may no longer exist.
      final summary = build(
        source: stats(allTime: stormputtNode(rounds: 500)),
        boxes: stormputtBoxes(const [0, 6, 5, 5, 4, 4, 3, 0, 0, 0, 0, 0]),
      );
      expect(summary.normal, isNull);
      expect(summary.baselineRounds, 0);
      expect(summary.thinBaseline, isFalse);
    });

    test('survives a missing stats snapshot', () {
      final summary = build(
        source: null,
        boxes: stormputtBoxes(const [0, 6, 5, 5, 4, 4, 3, 0, 0, 0, 0, 0]),
      );
      expect(summary.normal, isNull);
      expect(summary.dailyGoal, isNull);
      expect(summary.boxes, hasLength(6));
      expect(summary.level.rounds, 1);
    });
  });

  group('breakdown boxes', () {
    test('byLadder reports only the distances actually putted from', () {
      final boxes = RoundBoxes.byLadder(
        hitsPerDst: const [0, 0, 4, 0, 3, 0, 0, 0, 0, 0, 0, 0],
        puttsPerDst: const [0, 0, 6, 0, 6, 0, 0, 0, 0, 0, 0, 0],
        labels: const ['4m', '5m', '6m', '7m', '8m', '9m'],
        firstLadderIndex: 0,
      );
      expect(boxes.map((b) => b.label), ['6m', '8m']);
      expect(boxes.map((b) => b.distanceIndex), [2, 4]);
      expect(boxes.map((b) => b.hits), [4, 3]);
    });

    test('a labelless ladder index is skipped rather than mislabelled', () {
      final boxes = RoundBoxes.byLadder(
        hitsPerDst: const [0, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 5],
        puttsPerDst: const [0, 6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 6],
        labels: const ['5m', '6m'],
      );
      expect(boxes.map((b) => b.label), ['5m']);
    });
  });

  group('level ladder', () {
    test('steps at 10, 50, 100, 200, 500 and on up', () {
      expect(RoundSummaryService.levelFor(9).level, 0);
      expect(RoundSummaryService.levelFor(10).level, 1);
      expect(RoundSummaryService.levelFor(50).level, 2);
      expect(RoundSummaryService.levelFor(100).level, 3);
      expect(RoundSummaryService.levelFor(200).level, 4);
      expect(RoundSummaryService.levelFor(500).level, 5);
      expect(RoundSummaryService.levelFor(1000).level, 6);
    });

    test('tracks progress toward the next level', () {
      final level = RoundSummaryService.levelFor(30);
      expect(level.nextLevelAt, 50);
      expect(level.roundsToNext, 20);
      expect(level.progress, closeTo(0.5, 1e-9));
    });

    test('tops out at the end of the ladder', () {
      final level = RoundSummaryService.levelFor(30000);
      expect(level.nextLevelAt, isNull);
      expect(level.progress, 1);
    });

    test('sums every distance variant of a game into one level', () {
      // A level belongs to the game, not to each distance you play it from.
      final summary = build(
        source: stats(
          statsKey: 'twenty3',
          perGame: {
            'twenty3': {'rounds': 30},
            'twenty7': {'rounds': 19},
          },
        ),
        statsKey: 'twenty3',
        boxes: RoundBoxes.slices(
          hitsPerSet: const [3, 3, 3, 2],
          puttsPerSet: const [5, 5, 5, 5],
          setsPerBox: 1,
          distanceIndex: 3,
        ),
        roundPutts: 20,
        levelKeyPrefix: 'twenty',
      );
      expect(summary.level.rounds, 50);
      expect(summary.level.level, 2);
    });

    test('sums every survival setup, whose suffix carries a mode letter', () {
      // Survival is keyed by lives *and* mode ('survival3r'), and its keys
      // were plain digits before the modes existed. All of it is survival.
      final summary = build(
        source: stats(
          statsKey: 'survival3r',
          perGame: {
            'survival3r': {'rounds': 12},
            'survival2s': {'rounds': 7},
            'survival1': {'rounds': 30},
          },
        ),
        statsKey: 'survival3r',
        boxes: const [],
        stripTitle: '',
        roundPutts: 14,
        levelKeyPrefix: 'survival',
        model: ScoreModel.none,
      );
      expect(summary.level.rounds, 50);
      expect(summary.level.level, 2);
    });

    test('a variant prefix does not swallow a different game', () {
      // 'jyly' must not pick up 'jylylong' - the suffix has to be digits.
      final summary = build(
        source: stats(
          statsKey: 'jyly',
          perGame: {
            'jyly': {'rounds': 12},
            'jylylong': {'rounds': 40},
          },
        ),
        statsKey: 'jyly',
        boxes: stormputtBoxes(const [0, 6, 5, 5, 4, 4, 3, 0, 0, 0, 0, 0]),
        roundPutts: 100,
        levelKeyPrefix: 'jyly',
        model: ScoreModel.none,
      );
      expect(summary.level.rounds, 13);
    });
  });

  group('daily putt goal', () {
    test(
      'adds this round to the day total, since the snapshot predates it',
      () {
        final summary = build(
          source: stats(
            allTime: stormputtNode(rounds: 40),
            dayGoal: 150,
            dayPutts: 106,
          ),
          boxes: stormputtBoxes(const [0, 6, 5, 5, 4, 4, 3, 0, 0, 0, 0, 0]),
        );
        expect(summary.dailyGoal!.putts, 142);
        expect(summary.dailyGoal!.reached, isFalse);
      },
    );

    test('is dropped when no goal is set', () {
      final summary = build(
        source: stats(allTime: stormputtNode(rounds: 40)),
        boxes: stormputtBoxes(const [0, 6, 5, 5, 4, 4, 3, 0, 0, 0, 0, 0]),
      );
      expect(summary.dailyGoal, isNull);
    });
  });
}
