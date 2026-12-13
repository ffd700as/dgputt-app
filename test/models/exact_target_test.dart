import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/match_rules.dart';
import 'package:flutter_test/flutter_test.dart';

/// Two stations of 5 putts at 1 point a hit, exactly 12 to win.
FormatConfig _cfg({int target = 12, int weight = 1}) => FormatConfig(
  id: 'custom',
  name: 'Exact',
  version: 1,
  stations: [
    StationDef(key: 'S1', putts: 5, weight: weight),
    StationDef(key: 'S2', putts: 5, weight: weight),
  ],
  roundEnd: RoundEnd.targetScore,
  targetScore: target,
  targetExact: true,
  maxLaps: 3,
);

typedef _Member = ({List<int> hits, List<int> putts, List<int>? masks});

_Member _m(List<int> hits, List<int> putts) =>
    (hits: hits, putts: putts, masks: null);

MatchSide _solo(List<int> hits, List<int> putts) => MatchSide(
  members: [
    (
      hits: hits,
      putts: putts,
      masks: null,
      timeMs: 0,
      timeFinal: true,
      timeUpEnd: null,
    ),
  ],
  doubles: false,
);

void main() {
  group('Exact target', () {
    test('stored and read back; off by default', () {
      final FormatConfig back = FormatConfig.fromJson(_cfg().toJson());
      expect(back.targetExact, isTrue);
      expect(back.isExactTarget, isTrue);
      final Map<String, dynamic> old = _cfg().toJson()..remove('targetExact');
      expect(FormatConfig.fromJson(old).isExactTarget, isFalse);
    });

    test('putts drop to the points left', () {
      final FormatConfig cfg = _cfg();
      expect(cfg.exactPuttsAt(0, 12), 5);
      expect(cfg.exactPuttsAt(0, 3), 3);
      expect(cfg.exactPuttsAt(0, 1), 1);
      // 2 points a hit, 3 left: 2 putts can reach it (and overshoot).
      expect(_cfg(weight: 2).exactPuttsAt(0, 3), 2);
      expect(_cfg(weight: 2).exactPuttsAt(0, 4), 2);
      // A one-player doubles team counts double.
      expect(cfg.exactPuttsAt(0, 4, factor: 2), 2);
    });

    test('hits the target exactly', () {
      final FormatConfig cfg = _cfg();
      // 5, then 4 (3 left), then 3 of 3.
      final TargetProgress p = cfg.targetProgress([5, 4, 3], [5, 5, 3]);
      expect(p.points, 12);
      expect(p.reachedAt, 3);
      expect(cfg.roundPoints([5, 4, 3]), 12);
    });

    test('a station is played once its reduced putts are in', () {
      final FormatConfig cfg = _cfg();
      final TargetProgress p = cfg.targetProgress([5, 4, 1], [5, 5, 3]);
      expect(p.entered, 3);
      expect(p.points, 10);
      expect(p.reached, isFalse);
      final w = cfg.exactWalk([
        _m([5, 4, 1], [5, 5, 3]),
      ]);
      // 2 left on the next station: 2 putts.
      expect(w.nextPutts, 2);
    });

    test('going past it scores 0 for that station', () {
      final FormatConfig cfg = _cfg(target: 11, weight: 2);
      // 8 (3 left), then 2 putts; both made is 4, past 11: scores 0.
      final TargetProgress p = cfg.targetProgress([4, 2], [5, 2]);
      expect(p.points, 8);
      expect(p.entered, 2);
      expect(p.reached, isFalse);
      expect(cfg.roundPoints([4, 2]), 8);
    });

    test('nothing counts after the target', () {
      expect(_cfg().roundPoints([5, 5, 2, 4]), 12);
    });

    test('ranks on fewest stations to the target', () {
      final FormatConfig cfg = _cfg();
      final TargetProgress fast = cfg.targetProgress([5, 5, 2], [5, 5, 2]);
      final TargetProgress slow = cfg.targetProgress(
        [5, 4, 1, 2],
        [5, 5, 3, 2],
      );
      expect(cfg.targetRankValue(fast), greaterThan(cfg.targetRankValue(slow)));
    });
  });

  group('Exact target in doubles', () {
    test('putts and overshooting go by the team', () {
      final FormatConfig cfg = _cfg();
      // S1: 4 + 4 = 8 (4 left). S2: each putts 4; 3 + 2 = 5 is past, 0.
      // S1 again: 4 left, 4 putts each; 2 + 2 hits it.
      final w = cfg.exactWalk([
        _m([4, 3, 2], [5, 4, 4]),
        _m([4, 2, 2], [5, 4, 4]),
      ]);
      expect(w.points, 12);
      expect(w.memberPoints, [6, 6]);
      expect(w.reachedAt, 3);
      expect(
        cfg.teamReachedAt([
          _m([4, 3, 2], [5, 4, 4]),
          _m([4, 2, 2], [5, 4, 4]),
        ]),
        3,
      );
    });

    test('waits for both partners', () {
      final w = _cfg().exactWalk([
        _m([5, 5], [5, 5]),
        _m([1], [5]),
      ]);
      expect(w.entered, 1);
      expect(w.memberEntered, [2, 1]);
    });
  });

  group('Exact target in brackets', () {
    test('first to hit it exactly wins', () {
      final MatchRegulation reg = _cfg().matchRegulation(
        _solo([5, 5, 2], [5, 5, 2]),
        _solo([5, 4, 1], [5, 5, 3]),
      );
      expect(reg.decided, isTrue);
      expect(reg.stations, 3);
      expect(reg.winner, 0);
    });

    test('open until the other side played that station', () {
      final MatchRegulation reg = _cfg().matchRegulation(
        _solo([5, 5, 2], [5, 5, 2]),
        _solo([5, 4], [5, 5]),
      );
      expect(reg.decided, isFalse);
    });

    test('neither by the lap limit: more points wins', () {
      final FormatConfig cfg = _cfg(target: 40).copyWith(maxLaps: 1);
      final MatchRegulation reg = cfg.matchRegulation(
        _solo([5, 4], [5, 5]),
        _solo([5, 5], [5, 5]),
      );
      expect(reg.decided, isTrue);
      expect(reg.winner, 1);
    });
  });
}
