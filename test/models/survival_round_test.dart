import 'package:dgputt/models/format_config.dart';
import 'package:flutter_test/flutter_test.dart';

/// Survival, 2 lives, one 3-putt station starting at standard index 4.
const _cfg = FormatConfig(
  id: 'custom',
  name: 'T',
  version: 1,
  stations: [StationDef(key: 'S1', putts: 3, distanceIndex: 4)],
  distanceMode: StationDistanceMode.standard,
  roundEnd: RoundEnd.survival,
  maxLaps: 0,
);

List<int> _putts(int n) => List<int>.filled(n, 3);

void main() {
  test('plays like HORSE with lives instead of a word', () {
    expect(_cfg.isHorse, isTrue);
    expect(_cfg.isSurvival, isTrue);
    expect(_cfg.lives, 2);
    expect(_cfg.isCyclingRound, isTrue);
  });

  group('putt until every putt is made', () {
    test('misses add putts; a cleared station always has all hits', () {
      // Station 1 clean (3/3), station 2 one miss (3 made of 4 putts).
      final p = _cfg.targetProgress([3, 3], [3, 4]);
      expect(p.misses, 1);
      expect(p.entered, 2);
      expect(p.eliminated, isFalse);
      expect(p.points, 6);
    });

    test('out on the miss that costs the last life', () {
      // One miss on station 1, then out on station 2 (stored 0 hits,
      // 1 putt: the miss).
      final p = _cfg.targetProgress([3, 0], [4, 1]);
      expect(p.misses, 2);
      expect(p.eliminatedAt, 2);
      expect(p.complete, isTrue);
    });

    test('makes before the last miss count for the score', () {
      // One miss on station 1, then 2 made before the miss that costs the
      // last life on station 2 (stored 2 hits, 3 putts).
      final p = _cfg.targetProgress([3, 2], [4, 3]);
      expect(p.misses, 2);
      expect(p.eliminatedAt, 2);
      expect(p.points, 5);
    });

    test('out on the same station, more makes ranks higher', () {
      final fewer = _cfg.targetProgress([3, 0], [4, 1]);
      final more = _cfg.targetProgress([3, 2], [4, 3]);
      expect(
        _cfg.horseRankValue(more),
        greaterThan(_cfg.horseRankValue(fewer)),
      );
    });

    test('players out on the same station share the place', () {
      final a = _cfg.targetProgress([3, 0], [4, 1]);
      final b = _cfg.targetProgress([3, 0], [3, 2]);
      expect(_cfg.horseRankValue(a), _cfg.horseRankValue(b));
    });

    test('a later knock-out ranks higher', () {
      final early = _cfg.targetProgress([0], [2]);
      final late = _cfg.targetProgress([3, 0], [4, 1]);
      expect(
        _cfg.horseRankValue(late),
        greaterThan(_cfg.horseRankValue(early)),
      );
    });

    test('anyone still in ranks above a player who is out', () {
      // Out on station 3 with 6 points.
      final out = _cfg.targetProgress([3, 3, 0], [3, 3, 2]);
      expect(out.eliminated, isTrue);
      // Still in, one life left, 3 points.
      final alive = _cfg.targetProgress([3], [4]);
      expect(alive.eliminated, isFalse);
      expect(_cfg.horseRankValue(alive), greaterThan(_cfg.horseRankValue(out)));
    });

    test('equal scores: still in ranks above out', () {
      final out = _cfg.targetProgress([3, 0], [4, 1]);
      final alive = _cfg.targetProgress([3], [4]);
      expect(out.points, alive.points);
      expect(_cfg.horseRankValue(alive), greaterThan(_cfg.horseRankValue(out)));
    });

    test('summed over rounds, staying in longer still decides', () {
      final late = _cfg.targetProgress([3, 3, 0], [3, 3, 2]); // out on 3
      final early = _cfg.targetProgress([3, 2], [4, 3]); // out on 2
      expect(
        _cfg.horseRankValue(late) * 2,
        greaterThan(_cfg.horseRankValue(early) * 2),
      );
    });

    test('doubles share the lives; a one-player team counts double', () {
      ({List<int> hits, List<int> putts}) m(List<int> h, List<int> p) =>
          (hits: h, putts: p);
      final team = _cfg.teamHorseProgress([
        m([3], [4]),
        m([3], [3]),
      ]);
      expect(team.misses, 1);
      expect(team.entered, 1);
      final solo = _cfg.teamHorseProgress([
        m([3], [4]),
      ]);
      expect(solo.misses, 2);
      expect(solo.eliminatedAt, 1);
    });

    test('HORSE is unchanged: a miss is a letter, no extra putts', () {
      final horse = _cfg.copyWith(
        roundEnd: RoundEnd.survival,
        survivalLivesStyle: SurvivalLivesStyle.word,
        survivalPutting: SurvivalPutting.fixedPutts,
      );
      final p = horse.targetProgress([2, 3], _putts(2));
      expect(p.misses, 1);
      expect(p.entered, 2);
    });
  });

  test('lives label counts down and stops at 0', () {
    expect(_cfg.missesLabel(0), '2');
    expect(_cfg.missesLabel(1), '1');
    expect(_cfg.missesLabel(5), '0');
  });

  test('HORSE keeps its letters label', () {
    final horse = _cfg.copyWith(
      roundEnd: RoundEnd.survival,
      survivalLivesStyle: SurvivalLivesStyle.word,
      survivalPutting: SurvivalPutting.fixedPutts,
    );
    expect(horse.lives, 5);
    expect(horse.missesLabel(2), 'HO');
  });

  test('station points are ignored, one point per hit', () {
    expect(_cfg.stationPointsAt(0, 2), 2);
  });

  group('increasing distance', () {
    final inc = _cfg.copyWith(survivalIncreasing: true);

    test('standard steps one index per station played', () {
      expect(inc.isIncreasingSurvival, isTrue);
      expect(inc.stationAtSequence(0).distanceIndex, 4);
      expect(inc.stationAtSequence(1).distanceIndex, 5);
      expect(inc.stationAtSequence(3).distanceIndex, 7);
    });

    test('off: the station keeps its distance', () {
      expect(_cfg.stationAtSequence(3).distanceIndex, 4);
    });

    test('custom meters step 1 m, feet 3 ft', () {
      final m = inc.copyWith(
        distanceMode: StationDistanceMode.custom,
        distanceUnit: 'meter',
        stations: const [StationDef(key: 'S1', putts: 3, customDistance: '5')],
      );
      expect(m.stationAtSequence(2).customDistance, '7');
      final ft = m.copyWith(distanceUnit: 'feet');
      expect(ft.stationAtSequence(2).customDistance, '11');
      final half = m.copyWith(
        stations: const [
          StationDef(key: 'S1', putts: 3, customDistance: '4.5'),
        ],
      );
      expect(half.stationAtSequence(1).customDistance, '5.5');
    });

    test('standard label stays at the longest distance past the list', () {
      final String? label = inc.stationDistanceText(inc.stationAtSequence(9), [
        '1',
        '2',
        '3',
        '4',
        '5',
        '6',
      ]);
      expect(label, '6');
    });

    test('needs exactly one station with a starting distance', () {
      expect(inc.validate(), isNull);
      final two = inc.copyWith(
        stations: const [
          StationDef(key: 'S1', putts: 3, distanceIndex: 4),
          StationDef(key: 'S2', putts: 3, distanceIndex: 5),
        ],
      );
      expect(two.validate(), contains('one station'));
      final noStart = inc.copyWith(
        stations: const [StationDef(key: 'S1', putts: 3, distanceIndex: -1)],
      );
      expect(noStart.validate(), contains('starting distance'));
    });
  });

  test('lives and increasing survive JSON', () {
    final back = FormatConfig.fromJson(
      _cfg.copyWith(survivalLives: 4, survivalIncreasing: true).toJson(),
    );
    expect(back.roundEnd, RoundEnd.survival);
    expect(back.survivalLives, 4);
    expect(back.survivalIncreasing, isTrue);
    final clamped = FormatConfig.fromJson({
      ..._cfg.toJson(),
      'survivalLives': 12,
    });
    expect(clamped.survivalLives, FormatConfig.maxSurvivalLives);
  });

  group('merged Survival', () {
    test('a saved HORSE reads as Survival with a word and fixed putts', () {
      final legacy = FormatConfig.fromJson({
        ..._cfg.toJson()
          ..remove('survivalLivesStyle')
          ..remove('survivalPutting'),
        'roundEnd': 'horse',
        'horseWord': 'PIG',
      });
      expect(legacy.roundEnd, RoundEnd.survival);
      expect(legacy.usesWord, isTrue);
      expect(legacy.survivalPutting, SurvivalPutting.fixedPutts);
      expect(legacy.lives, 3);
      // Still stored as 'horse', so older app versions play it as HORSE.
      expect(legacy.toJson()['roundEnd'], 'horse');
    });

    test('a saved Survival reads as lives with every putt made', () {
      final legacy = FormatConfig.fromJson({
        ..._cfg.toJson()
          ..remove('survivalLivesStyle')
          ..remove('survivalPutting'),
      });
      expect(legacy.usesWord, isFalse);
      expect(legacy.isSurvival, isTrue);
      expect(legacy.toJson()['roundEnd'], 'survival');
    });

    test('word with every putt made shows letters, enters misses', () {
      final cfg = _cfg.copyWith(
        survivalLivesStyle: SurvivalLivesStyle.word,
        horseWord: 'PIG',
      );
      expect(cfg.isSurvival, isTrue);
      expect(cfg.lives, 3);
      expect(cfg.missesLabel(2), 'PI');
    });
  });

  group('lose missed putts', () {
    const lose = FormatConfig(
      id: 'custom',
      name: 'R',
      version: 1,
      stations: [StationDef(key: 'S1', putts: 4)],
      roundEnd: RoundEnd.survival,
      survivalLives: 4,
      survivalPutting: SurvivalPutting.losePutts,
      maxLaps: 0,
    );

    test('misses are gone at the next station, out of putts is out', () {
      expect(lose.isLosePutts, isTrue);
      expect(lose.isSurvival, isFalse);
      expect(lose.validate(), isNull);
      // 4 putts, 3 made; then 3 putts, 1 made; then 1 putt, missed.
      final p = lose.targetProgress([3, 1, 0], [4, 3, 1]);
      expect(p.points, 4);
      expect(p.misses, 4);
      expect(p.eliminatedAt, 3);
      expect(lose.losePuttsAvailable(1), 3);
      expect(lose.losePuttsAvailable(4), 0);
    });

    test('a station counts once anything is entered', () {
      final p = lose.targetProgress([2], [4]);
      expect(p.entered, 1);
      expect(p.eliminated, isFalse);
      expect(lose.targetProgress([], []).entered, 0);
    });

    test('staying in longest beats making more putts', () {
      // A: 4 of 4, then 0 of 4: out on S2 with 4 made.
      final a = lose.targetProgress([4, 0], [4, 4]);
      // B: 1 of 4, 1 of 1, 1 of 1, then 0 of 1: out on S4 with 3 made.
      final b = lose.targetProgress([1, 1, 1, 0], [4, 1, 1, 1]);
      expect(a.points, 4);
      expect(b.points, 3);
      expect(a.eliminatedAt, 2);
      expect(b.eliminatedAt, 4);
      expect(lose.horseRankValue(b), greaterThan(lose.horseRankValue(a)));
    });

    test('doubles share one pool; every miss shrinks it for both', () {
      // Lives 4. S1: both putt 4, A makes 3, B makes 4 -> 1 miss.
      // S2: both putt 3, A makes 1, B makes 0 -> 5 misses: out.
      final team = lose.teamHorseProgress([
        (hits: [3, 1], putts: [4, 3]),
        (hits: [4, 0], putts: [4, 3]),
      ]);
      expect(team.misses, 6);
      expect(team.eliminatedAt, 2);
      expect(team.points, 8);
    });

    test('needs one station that starts with one putt per life', () {
      expect(
        lose
            .copyWith(stations: const [StationDef(key: 'S1', putts: 3)])
            .validate(),
        isNotNull,
      );
      expect(
        lose
            .copyWith(
              stations: const [
                StationDef(key: 'S1', putts: 4),
                StationDef(key: 'S2', putts: 4),
              ],
            )
            .validate(),
        isNotNull,
      );
    });

    test('settings survive JSON', () {
      final back = FormatConfig.fromJson(lose.toJson());
      expect(back.isLosePutts, isTrue);
      expect(back.usesWord, isFalse);
      expect(back.toJson()['roundEnd'], 'survival');
    });
  });
}
