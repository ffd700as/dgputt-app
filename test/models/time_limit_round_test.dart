import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/match_rules.dart';
import 'package:flutter_test/flutter_test.dart';

/// Score with a time limit: three stations of 5 putts, 1, 2 and 3 points
/// per hit, two minutes.
FormatConfig _cfg({
  int seconds = 120,
  StationOrder order = StationOrder.inOrder,
  bool tiesOnTime = false,
  StationPointsRules points = const StationPointsRules(),
}) => FormatConfig(
  id: 'custom',
  name: 'Two minute drill',
  version: 1,
  stations: [
    for (int i = 0; i < 3; i++)
      StationDef(key: 'S${i + 1}', putts: 5, weight: i + 1, points: points),
  ],
  roundEnd: RoundEnd.allStations,
  stationOrder: order,
  scoreTiesOnTime: tiesOnTime,
  timeLimitSeconds: seconds,
);

List<int> _fives(int n) => List<int>.filled(n, 5);

MatchSide _solo(List<int> hits, int? timeUpEnd) => MatchSide(
  members: [
    (
      hits: hits,
      putts: _fives(hits.length),
      masks: null,
      timeMs: 0,
      timeFinal: timeUpEnd != null,
      timeUpEnd: timeUpEnd,
    ),
  ],
  doubles: false,
);

void main() {
  group('Time limit', () {
    test('stored and read back', () {
      final FormatConfig back = FormatConfig.fromJson(_cfg().toJson());
      expect(back.timeLimitSeconds, 120);
      expect(back.isTimeLimit, isTrue);
      expect(back.isTimed, isTrue);
      expect(back.isContinuousTime, isTrue);
      expect(back.isCyclingRound, isTrue);
      expect(back.usesMatchRule, isTrue);
      expect(back.validate(), isNull);
    });

    test('older saves have no time limit', () {
      final Map<String, dynamic> json = _cfg().toJson()
        ..remove('timeLimitSeconds');
      final FormatConfig back = FormatConfig.fromJson(json);
      expect(back.timeLimitSeconds, 0);
      expect(back.isTimeLimit, isFalse);
      expect(back.isCyclingRound, isFalse);
    });

    test('odd saved values snap to a choice', () {
      expect(FormatConfig.cleanTimeLimitSeconds(-5), 0);
      expect(FormatConfig.cleanTimeLimitSeconds(100), 120);
      expect(FormatConfig.cleanTimeLimitSeconds(99999), 900);
    });

    test('only Score in order, and it replaces settling ties on time', () {
      expect(_cfg(order: StationOrder.byMakes).isTimeLimit, isFalse);
      final FormatConfig both = _cfg(tiesOnTime: true);
      expect(both.isTimeLimit, isTrue);
      expect(both.isScoreTiesOnTime, isFalse);
    });

    test('stations repeat in order', () {
      final FormatConfig cfg = _cfg();
      expect(
        [for (int s = 0; s < 7; s++) cfg.stationIndexForSequence(s)],
        [0, 1, 2, 0, 1, 2, 0],
      );
    });

    test('labels', () {
      expect(FormatConfig.timeLimitLabel(30), '30 s');
      expect(FormatConfig.timeLimitLabel(120), '2 min');
      expect(FormatConfig.timeLimitLabel(90), '1 min 30 s');
    });
  });

  group('Time limit end', () {
    final FormatConfig cfg = _cfg(seconds: 60);

    test('open while there is time left', () {
      expect(cfg.timeLimitEndAt([20000, 20000], 59999), isNull);
    });

    test('the station putted at the buzzer counts', () {
      // Two stations took 40 s; the third was under way at 60 s.
      expect(cfg.timeLimitEndAt([20000, 20000], 60000), 3);
      // Its score entered later: its share runs to the buzzer.
      expect(cfg.timeLimitEndAt([20000, 20000, 20000], 60000), 3);
    });

    test('a station started after the buzzer does not count', () {
      expect(cfg.timeLimitEndAt([30000, 30000, 0], 60000), 2);
    });

    test('nothing entered before the buzzer: the first station counts', () {
      expect(cfg.timeLimitEndAt(null, 60000), 1);
    });

    test('without a time limit there is no end', () {
      expect(_cfg(seconds: 0).timeLimitEndAt([60000], 60000), isNull);
    });
  });

  group('Time limit scoring', () {
    test('points per hit, stations repeating, cut at the end', () {
      final FormatConfig cfg = _cfg();
      // S1 4 made, S2 3, S3 5, S1 again 2: 4 + 6 + 15 + 2.
      final List<int> hits = [4, 3, 5, 2];
      final TargetProgress open = cfg.targetProgress(hits, _fives(4));
      expect(open.points, 27);
      expect(open.entered, 4);
      expect(open.complete, isFalse);
      expect(open.reached, isFalse);

      final TargetProgress done = cfg.targetProgress(hits, _fives(4), endAt: 4);
      expect(done.complete, isTrue);
      expect(done.points, 27);

      // A station entered past the end doesn't count.
      final TargetProgress cut = cfg.targetProgress(
        [...hits, 5],
        _fives(5),
        endAt: 4,
      );
      expect(cut.points, 27);
    });

    test('never ends on a target score', () {
      final FormatConfig cfg = _cfg();
      final TargetProgress p = cfg.targetProgress(
        List<int>.filled(30, 5),
        _fives(30),
      );
      expect(p.reached, isFalse);
      expect(p.complete, isFalse);
      expect(p.entered, 30);
    });

    test('bonuses do not apply', () {
      const StationPointsRules withBonus = StationPointsRules(
        allBonus: StationBonus(enabled: true, points: 10),
        firstBonus: StationBonus(enabled: true, points: 2),
      );
      final FormatConfig cfg = _cfg(points: withBonus);
      expect(cfg.stationPointsAt(0, 5, madeMask: 31), 5);
      // The same stations without a time limit do get them.
      final FormatConfig plain = _cfg(seconds: 0, points: withBonus);
      expect(plain.stationPointsAt(0, 5, madeMask: 31), 17);
    });

    test('escalating scoring still applies', () {
      final FormatConfig cfg = _cfg(
        points: const StationPointsRules(scoring: StationScoring.escalating),
      );
      // 3 made at 1 point per hit: 1 + 2 + 3.
      expect(cfg.stationPointsAt(0, 3), 6);
    });
  });

  group('Time limit brackets', () {
    final FormatConfig cfg = _cfg();

    test('open until both clocks ran out and the last station is in', () {
      final MatchRegulation reg = cfg.matchRegulation(
        _solo([5, 5, 5], 3),
        _solo([1, 1], null),
      );
      expect(reg.decided, isFalse);
      expect(reg.stations, 3);
    });

    test('more points up to each own buzzer wins', () {
      // A: 5 + 10 = 15 over two stations. B: 2 + 4 + 6 = 12 over three.
      final MatchRegulation reg = cfg.matchRegulation(
        _solo([5, 5], 2),
        _solo([2, 2, 2], 3),
      );
      expect(reg.decided, isTrue);
      expect(reg.winner, 0);
      expect(reg.stations, 3);
    });

    test('stations past a player\'s own buzzer do not count', () {
      final MatchRegulation reg = cfg.matchRegulation(
        _solo([5, 5, 5], 2),
        _solo([5, 5, 0], 3),
      );
      expect(reg.decided, isTrue);
      // A's third station is past their buzzer: 15 each, level, so the
      // hit percentage over the pages shown decides (A made more).
      expect(reg.winner, 0);
    });
  });
}
