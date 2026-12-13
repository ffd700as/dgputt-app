import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/match_rules.dart';
import 'package:flutter_test/flutter_test.dart';

/// JYLY as Score by makes: 5 putts, 5 to 10 m worth their distance.
FormatConfig _jyly({int attempts = 20}) => FormatConfig(
  id: 'custom',
  name: 'JYLY',
  version: 1,
  stations: [
    for (int i = 0; i < 6; i++)
      StationDef(
        key: 'S${i + 1}',
        putts: 5,
        distanceIndex: 1 + i,
        weight: 5 + i,
      ),
  ],
  distanceMode: StationDistanceMode.standard,
  roundEnd: RoundEnd.allStations,
  stationOrder: StationOrder.byMakes,
  byMakesAttempts: attempts,
);

List<int> _fives(int n) => List<int>.filled(n, 5);

MatchSide _solo(List<int> hits) => MatchSide(
  members: [
    (
      hits: hits,
      putts: _fives(hits.length),
      masks: null,
      timeMs: 0,
      timeFinal: true,
      timeUpEnd: null,
    ),
  ],
  doubles: false,
);

void main() {
  group('Score by makes', () {
    test('stored and read back', () {
      final FormatConfig back = FormatConfig.fromJson(_jyly().toJson());
      expect(back.roundEnd, RoundEnd.allStations);
      expect(back.stationOrder, StationOrder.byMakes);
      expect(back.byMakesAttempts, 20);
      expect(back.isByMakes, isTrue);
      expect(back.perPlayerStation, isTrue);
      expect(back.isCyclingRound, isTrue);
      expect(back.onePointPerHit, isFalse);
      expect(back.maxSequences, 20);
      expect(back.validate(), isNull);
    });

    test('older saves stay in order', () {
      final Map<String, dynamic> json = _jyly().toJson()
        ..remove('stationOrder')
        ..remove('byMakesAttempts');
      final FormatConfig back = FormatConfig.fromJson(json);
      expect(back.stationOrder, StationOrder.inOrder);
      expect(back.isByMakes, isFalse);
      expect(back.isCyclingRound, isFalse);
    });

    test('starts on the last station; makes pick the next', () {
      final FormatConfig cfg = _jyly();
      final List<int> hits = [3, 0, 5, 2];
      expect(cfg.byMakesStationAt(hits, 0), 5); // 10 m
      expect(cfg.byMakesStationAt(hits, 1), 3); // 3 made: 8 m
      expect(cfg.byMakesStationAt(hits, 2), 0); // none: 5 m
      expect(cfg.byMakesStationAt(hits, 3), 5); // all: 10 m
      expect(cfg.byMakesStationAt(hits, 4), 2); // 2 made: 7 m
      expect(cfg.byMakesStations(hits, 5), [5, 3, 0, 5, 2]);
      expect(cfg.ownStationAt(hits, _fives(4), 2), 0);
    });

    test('points are makes times the distance played from', () {
      final FormatConfig cfg = _jyly();
      // 3 at 10 m, 0 at 8 m, 5 at 5 m, 2 at 10 m.
      expect(cfg.roundPoints([3, 0, 5, 2]), 30 + 0 + 25 + 20);
      final TargetProgress p = cfg.targetProgress([3, 0, 5, 2], _fives(4));
      expect(p.points, 75);
      expect(p.entered, 4);
      expect(p.reached, isFalse);
      expect(p.complete, isFalse);
    });

    test('the round is over after the attempts', () {
      final FormatConfig cfg = _jyly(attempts: 5);
      final TargetProgress p = cfg.targetProgress(_fives(7), _fives(7));
      expect(p.entered, 5);
      expect(p.complete, isTrue);
      expect(p.points, 5 * 50);
      expect(cfg.maxPoints, 5 * 50);
      // Nothing counts past the last attempt.
      expect(cfg.roundPoints(_fives(7)), 250);
    });

    test('ranks on points', () {
      final FormatConfig cfg = _jyly();
      final TargetProgress a = cfg.targetProgress([5, 5], _fives(2));
      final TargetProgress b = cfg.targetProgress([4, 5], _fives(2));
      expect(cfg.targetRankValue(a), greaterThan(cfg.targetRankValue(b)));
    });

    test('station bonuses apply per attempt', () {
      final FormatConfig base = _jyly();
      final FormatConfig cfg = base.copyWith(
        stations: [
          for (final StationDef st in base.stations)
            st.copyWith(
              points: const StationPointsRules(
                allBonus: StationBonus(enabled: true, points: 10),
              ),
            ),
        ],
      );
      // 5 at 10 m with the bonus, then 4 at 10 m.
      expect(cfg.roundPoints([5, 4]), 50 + 10 + 40);
    });

    test('needs one station per number of makes, same putts', () {
      final FormatConfig cfg = _jyly();
      expect(
        cfg.copyWith(stations: cfg.stations.take(5).toList()).validate(),
        contains('6 stations for 5 putts'),
      );
      final List<StationDef> mixed = List<StationDef>.from(cfg.stations);
      mixed[2] = mixed[2].copyWith(putts: 4);
      expect(cfg.copyWith(stations: mixed).validate(), contains('same putts'));
    });

    test('never settles on time', () {
      final FormatConfig cfg = _jyly().copyWith(scoreTiesOnTime: true);
      expect(cfg.isScoreTiesOnTime, isFalse);
      expect(cfg.isTimed, isFalse);
    });
  });

  group('Score by makes in brackets', () {
    test('uses the match rule', () {
      expect(_jyly().usesMatchRule, isTrue);
    });

    test('open until both sides played every attempt', () {
      final FormatConfig cfg = _jyly(attempts: 5);
      final MatchRegulation reg = cfg.matchRegulation(
        _solo(_fives(5)),
        _solo([1, 1, 1]),
      );
      expect(reg.decided, isFalse);
    });

    test('more points wins', () {
      final FormatConfig cfg = _jyly(attempts: 5);
      final MatchRegulation reg = cfg.matchRegulation(
        _solo([5, 4, 5, 5, 5]),
        _solo(_fives(5)),
      );
      expect(reg.decided, isTrue);
      expect(reg.winner, 1);
    });
  });
}
