import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/match_rules.dart';
import 'package:flutter_test/flutter_test.dart';

/// A ladder of 3 stations, 2 putts an attempt, there and back (Runsjø).
const _cfg = FormatConfig(
  id: 'custom',
  name: 'Gauntlet',
  version: 1,
  stations: [
    StationDef(key: 'S1', putts: 2),
    StationDef(key: 'S2', putts: 2),
    StationDef(key: 'S3', putts: 2),
  ],
  roundEnd: RoundEnd.gauntlet,
  gauntletRoute: GauntletRoute.thereAndBack,
);

/// Three challenge stations with their own putts, one way.
const _challenges = FormatConfig(
  id: 'custom',
  name: 'Challenges',
  version: 1,
  stations: [
    StationDef(key: 'S1', putts: 1),
    StationDef(key: 'S2', putts: 3),
    StationDef(key: 'S3', putts: 2),
  ],
  roundEnd: RoundEnd.gauntlet,
);

GauntletState _walk(List<int> hits) =>
    _cfg.gauntletState(hits, List<int>.filled(hits.length, 2));

MatchSide _solo(List<int> hits) => MatchSide(
  members: [
    (
      hits: hits,
      putts: List<int>.filled(hits.length, 2),
      masks: null,
      timeMs: 0,
      timeFinal: true,
      timeUpEnd: null,
    ),
  ],
  doubles: false,
);

void main() {
  group('Gauntlet ladder', () {
    test('stored as gauntlet and read back', () {
      final FormatConfig back = FormatConfig.fromJson(_cfg.toJson());
      expect(back.roundEnd, RoundEnd.gauntlet);
      expect(back.gauntletRoute, GauntletRoute.thereAndBack);
      expect(back.gauntletAfterMiss, GauntletMiss.backOne);
      expect(back.isGauntlet, isTrue);
      expect(back.isCyclingRound, isTrue);
      expect(back.onePointPerHit, isTrue);
    });

    test('a clean round: up to the top, back down, done', () {
      // S1, S2, S3 (turn), S2, S1 (finish).
      final GauntletState st = _walk([2, 2, 2, 2, 2]);
      expect(st.finishedAt, 5);
      expect(st.putts, 10);
      expect(st.made, 10);
    });

    test('one made stays; none made steps back, never below S1', () {
      expect(_walk([1]).station, 0);
      expect(_walk([0]).station, 0);
      expect(_walk([2, 1]).station, 1);
      expect(_walk([2, 0]).station, 0);
    });

    test('on the way down, none made goes back up, never past the top', () {
      // Turned at S3 and down to S2, then a double miss: back to S3.
      final GauntletState st = _walk([2, 2, 2, 0]);
      expect(st.goingUp, isFalse);
      expect(st.station, 2);
      expect(_walk([2, 2, 2, 0, 0]).station, 2);
    });

    test('each attempt is at the station the earlier ones left you on', () {
      final List<int> hits = [2, 0, 2, 2];
      final List<int> putts = List<int>.filled(4, 2);
      expect(
        [for (int i = 0; i < 4; i++) _cfg.gauntletStationAt(hits, putts, i)],
        [0, 1, 0, 1],
      );
    });

    test('an attempt counts once all its putts are in', () {
      final GauntletState st = _cfg.gauntletState([2, 1], [2, 1]);
      expect(st.attempts, 1);
      expect(st.station, 1);
    });

    test('ends after the most attempts allowed', () {
      expect(_cfg.maxSequences, FormatConfig.defaultGauntletMaxAttempts);
      final FormatConfig short = _cfg.copyWith(gauntletMaxAttempts: 10);
      final GauntletState st = short.gauntletState(
        List<int>.filled(30, 1),
        List<int>.filled(30, 2),
      );
      expect(st.attempts, 10);
      expect(st.outOfAttempts, isTrue);
      expect(st.finishedAt, isNull);
      final TargetProgress p = short.targetProgress(
        List<int>.filled(30, 1),
        List<int>.filled(30, 2),
      );
      expect(p.complete, isTrue);
      expect(p.reached, isFalse);
    });

    test('max attempts survive a write and a read, cleaned to a choice', () {
      expect(
        FormatConfig.fromJson(
          _cfg.copyWith(gauntletMaxAttempts: 20).toJson(),
        ).gauntletMaxAttempts,
        20,
      );
      expect(FormatConfig.cleanGauntletMaxAttempts(12), 15);
      expect(FormatConfig.cleanGauntletMaxAttempts(500), 100);
      expect(FormatConfig.cleanGauntletMaxAttempts(null), 50);
    });

    test('fewer putts down ranks first; down beats not down', () {
      final int fast = _cfg.gauntletRankValue(_walk([2, 2, 2, 2, 2]));
      final int slow = _cfg.gauntletRankValue(_walk([2, 1, 2, 2, 2, 2]));
      final int notDown = _cfg.gauntletRankValue(_walk([2, 2, 2, 2]));
      final int lower = _cfg.gauntletRankValue(_walk([2, 2]));
      expect(fast, greaterThan(slow));
      expect(slow, greaterThan(notDown));
      expect(notDown, greaterThan(lower));
    });

    test('target progress: entered attempts, reached when down', () {
      final List<int> hits = [2, 2, 2, 2, 2];
      final TargetProgress p = _cfg.targetProgress(
        hits,
        List<int>.filled(5, 2),
      );
      expect(p.entered, 5);
      expect(p.reachedAt, 5);
      expect(p.complete, isTrue);
    });

    test('there and back needs two stations; putts can differ', () {
      expect(
        _cfg.copyWith(stations: [_cfg.stations.first]).validate(),
        isNotNull,
      );
      expect(
        _challenges.copyWith(stations: [_challenges.stations.first]).validate(),
        isNull,
      );
      expect(_challenges.validate(), isNull);
      expect(_cfg.validate(), isNull);
    });
  });

  group('Gauntlet one way, challenge stations', () {
    test('new formats default to one way, stepping back', () {
      expect(_challenges.gauntletRoute, GauntletRoute.oneWay);
      expect(_challenges.gauntletThereAndBack, isFalse);
      expect(_challenges.gauntletAfterMiss, GauntletMiss.backOne);
    });

    test('each attempt takes its own station\'s putts', () {
      // S1 (1 putt) cleared, S2 (3 putts) 2 made, S2 cleared, S3 cleared.
      final GauntletState st = _challenges.gauntletState(
        [1, 2, 3, 2],
        [1, 3, 3, 2],
      );
      expect(st.finishedAt, 4);
      expect(st.putts, 9);
    });

    test('an attempt short of its station\'s putts is not in yet', () {
      final GauntletState st = _challenges.gauntletState([1, 2], [1, 2]);
      expect(st.attempts, 1);
      expect(st.station, 1);
    });

    test('without step back a full miss just tries again', () {
      final FormatConfig noBack = _challenges.copyWith(
        gauntletAfterMiss: GauntletMiss.tryAgain,
      );
      final GauntletState st = noBack.gauntletState([1, 0], [1, 3]);
      expect(st.station, 1);
      expect(_challenges.gauntletState([1, 0], [1, 3]).station, 0);
    });

    test('ranks by stations cleared, then fewer putts', () {
      final int through = _challenges.gauntletRankValue(
        _challenges.gauntletState([1, 3, 2], [1, 3, 2]),
      );
      final int onS3 = _challenges.gauntletRankValue(
        _challenges.gauntletState([1, 3], [1, 3]),
      );
      final int onS2 = _challenges.gauntletRankValue(
        _challenges.gauntletState([1], [1]),
      );
      expect(through, greaterThan(onS3));
      expect(onS3, greaterThan(onS2));
    });
  });

  group('Gauntlet bracket match', () {
    test('uses a match rule', () => expect(_cfg.usesMatchRule, isTrue));

    test('fewer putts down wins once both are down', () {
      final r = _cfg.matchRegulation(
        _solo([2, 2, 2, 2, 2]),
        _solo([2, 1, 2, 2, 2, 2]),
      );
      expect(r.decided, isTrue);
      expect(r.winner, 0);
    });

    test('decided early when the other side already used more putts', () {
      final r = _cfg.matchRegulation(
        _solo([2, 2, 2, 2, 2]),
        _solo([1, 1, 1, 1, 1, 1]),
      );
      expect(r.decided, isTrue);
      expect(r.winner, 0);
    });

    test('open while the other side can still finish in fewer putts', () {
      final r = _cfg.matchRegulation(_solo([2, 1, 2, 2, 2, 2]), _solo([2, 2]));
      expect(r.decided, isFalse);
    });
  });

  group('Gauntlet ladder from a first and last distance', () {
    test('standard: one station per distance index, both ways', () {
      final List<StationDef> up = FormatConfig.ladderStations(
        mode: StationDistanceMode.standard,
        unit: 'meter',
        first: 1,
        last: 4,
        putts: 2,
      );
      expect([for (final s in up) s.distanceIndex], [1, 2, 3, 4]);
      expect([for (final s in up) s.key], ['S1', 'S2', 'S3', 'S4']);
      expect(up.every((s) => s.putts == 2), isTrue);
      final List<StationDef> down = FormatConfig.ladderStations(
        mode: StationDistanceMode.standard,
        unit: 'meter',
        first: 3,
        last: 1,
        putts: 1,
      );
      expect([for (final s in down) s.distanceIndex], [3, 2, 1]);
    });

    test('custom: 1 m or 3 ft steps, ending on the last distance', () {
      final List<StationDef> m = FormatConfig.ladderStations(
        mode: StationDistanceMode.custom,
        unit: 'meter',
        first: 5,
        last: 8,
        putts: 2,
      );
      expect([for (final s in m) s.customDistance], ['5', '6', '7', '8']);
      final List<StationDef> ft = FormatConfig.ladderStations(
        mode: StationDistanceMode.custom,
        unit: 'feet',
        first: 15,
        last: 25,
        putts: 2,
      );
      expect(
        [for (final s in ft) s.customDistance],
        ['15', '18', '21', '24', '25'],
      );
    });

    test('at most 36 stations', () {
      expect(
        FormatConfig.ladderStations(
          mode: StationDistanceMode.custom,
          unit: 'meter',
          first: 1,
          last: 99,
          putts: 2,
        ).length,
        36,
      );
    });

    test('the ladder setting is stored', () {
      expect(
        FormatConfig.fromJson(
          _cfg.copyWith(gauntletLadder: true).toJson(),
        ).gauntletLadder,
        isTrue,
      );
    });
  });

  group('Gauntlet makes to advance', () {
    /// 3 stations of 3 putts, one way, 2 makes clear a station.
    final FormatConfig twoOfThree = _challenges.copyWith(
      stations: const [
        StationDef(key: 'S1', putts: 3),
        StationDef(key: 'S2', putts: 3),
        StationDef(key: 'S3', putts: 1),
      ],
      gauntletMakesToAdvance: 2,
    );

    test('defaults to all putts', () {
      expect(_challenges.gauntletMakesToAdvance, 0);
      expect(_challenges.gauntletMakesNeeded(_challenges.stations[1]), 3);
    });

    test('enough makes clear a station; a smaller station needs all', () {
      expect(twoOfThree.gauntletMakesNeeded(twoOfThree.stations[0]), 2);
      expect(twoOfThree.gauntletMakesNeeded(twoOfThree.stations[2]), 1);
      // 2 of 3, 1 of 3 (stay), 2 of 3, then the 1-putt station.
      final GauntletState st = twoOfThree.gauntletState(
        [2, 1, 2, 1],
        [3, 3, 3, 1],
      );
      expect(st.finishedAt, 4);
      expect(st.putts, 10);
    });

    test('stored and read back', () {
      expect(
        FormatConfig.fromJson(twoOfThree.toJson()).gauntletMakesToAdvance,
        2,
      );
    });
  });

  group('Gauntlet after a miss: back to start', () {
    final FormatConfig strict = _cfg.copyWith(
      gauntletAfterMiss: GauntletMiss.backToStart,
    );

    test('2 made moves on, 1 made goes back one, 0 made back to S1', () {
      // S1 -> S2 -> S3, then 1 made: back to S2.
      expect(
        strict.gauntletState([2, 2, 1], List<int>.filled(3, 2)).station,
        1,
      );
      // S1 -> S2 -> S3, then 0 made: back to S1.
      expect(
        strict.gauntletState([2, 2, 0], List<int>.filled(3, 2)).station,
        0,
      );
    });

    test('on the way down, a full miss starts the whole route again', () {
      // Up, turn at S3, down to S2, then 0 made: S1 and climbing again.
      final GauntletState st = strict.gauntletState([
        2,
        2,
        2,
        0,
      ], List<int>.filled(4, 2));
      expect(st.station, 0);
      expect(st.goingUp, isTrue);
    });

    test('on the way down, some made goes back up one', () {
      final GauntletState st = strict.gauntletState([
        2,
        2,
        2,
        1,
      ], List<int>.filled(4, 2));
      expect(st.goingUp, isFalse);
      expect(st.station, 2);
    });

    test('more than one made but not enough: stay', () {
      final FormatConfig threes = strict.copyWith(
        stations: const [
          StationDef(key: 'S1', putts: 3),
          StationDef(key: 'S2', putts: 3),
          StationDef(key: 'S3', putts: 3),
        ],
      );
      // S1 -> S2, then 2 of 3: stay on S2; then 1 of 3: back to S1.
      expect(threes.gauntletState([3, 2], [3, 3]).station, 1);
      expect(threes.gauntletState([3, 2, 1], [3, 3, 3]).station, 0);
    });

    test('stored, and the old step-back switch still reads', () {
      expect(
        FormatConfig.fromJson(strict.toJson()).gauntletAfterMiss,
        GauntletMiss.backToStart,
      );
      final Map<String, dynamic> old = _cfg.toJson()
        ..remove('gauntletAfterMiss')
        ..['gauntletStepBack'] = false;
      expect(
        FormatConfig.fromJson(old).gauntletAfterMiss,
        GauntletMiss.tryAgain,
      );
    });
  });
}
