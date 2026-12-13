import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/match_rules.dart';
import 'package:flutter_test/flutter_test.dart';

/// 2 stations of 2 putts.
const _base = FormatConfig(
  id: 'custom',
  name: 'T',
  version: 1,
  stations: [
    StationDef(key: 'S1', putts: 2),
    StationDef(key: 'S2', putts: 2),
  ],
);

MatchMember _m(List<int> hits, {List<int>? putts, int time = 0}) => (
  hits: hits,
  putts: putts ?? List<int>.filled(hits.length, 2),
  masks: null,
  timeMs: time,
  timeFinal: true,
  timeUpEnd: null,
);

MatchSide _solo(MatchMember m) => MatchSide(members: [m], doubles: false);

void main() {
  group('target score', () {
    final cfg = _base.copyWith(
      roundEnd: RoundEnd.targetScore,
      targetScore: 4,
      maxLaps: 2,
    );

    test('open until a side reaches the target on a station both played', () {
      final r = cfg.matchRegulation(_solo(_m([2, 2])), _solo(_m([1])));
      expect(r.decided, isFalse);
      expect(r.stations, 3);
    });

    test('first to the target wins', () {
      final r = cfg.matchRegulation(_solo(_m([2, 2])), _solo(_m([1, 2])));
      expect(r.decided, isTrue);
      expect(r.winner, 0);
      expect(r.stations, 2);
    });

    test('both on the same station: more points, level is a tie', () {
      final more = cfg.matchRegulation(_solo(_m([2, 2])), _solo(_m([2, 1, 0])));
      expect(more.winner, 0); // A reaches 4 on S2, B has 3
      final both = cfg.copyWith(targetScore: 3);
      final r = both.matchRegulation(_solo(_m([2, 2])), _solo(_m([1, 2])));
      expect(r.winner, 0);
      final tie = both.matchRegulation(_solo(_m([2, 2])), _solo(_m([2, 2])));
      expect(tie.tied, isTrue);
    });

    test('lap limit out decides on points', () {
      final r = cfg
          .copyWith(targetScore: 99)
          .matchRegulation(_solo(_m([1, 1, 1, 1])), _solo(_m([0, 1, 1, 1])));
      expect(r.decided, isTrue);
      expect(r.winner, 0);
      expect(r.stations, 4);
    });

    test('a one-player doubles team counts double', () {
      final lone = MatchSide(
        members: [
          _m([1, 1]),
        ],
        doubles: true,
      );
      final team = MatchSide(
        members: [
          _m([1, 0]),
          _m([0, 0]),
        ],
        doubles: true,
      );
      final r = cfg.matchRegulation(lone, team);
      expect(r.winner, 0); // 4 points on S2
    });
  });

  group('HORSE', () {
    final cfg = _base.copyWith(
      roundEnd: RoundEnd.survival,
      survivalLivesStyle: SurvivalLivesStyle.word,
      survivalPutting: SurvivalPutting.fixedPutts,
      horseWord: 'PIG',
      maxLaps: 3,
    );

    test('the side still in wins', () {
      // A misses 3 by station 2 (out); B misses 1.
      final r = cfg.matchRegulation(_solo(_m([0, 1])), _solo(_m([2, 1])));
      expect(r.decided, isTrue);
      expect(r.winner, 1);
      expect(r.stations, 2);
    });

    test('out on the same station is a tie', () {
      final r = cfg.matchRegulation(_solo(_m([0, 1])), _solo(_m([1, 0])));
      expect(r.tied, isTrue);
    });

    test('waits for the other side to play the station', () {
      final r = cfg.matchRegulation(_solo(_m([0, 1])), _solo(_m([2])));
      expect(r.decided, isFalse);
      expect(r.stations, 2);
    });

    test('lap limit out: fewest misses, level is a tie', () {
      final short = cfg.copyWith(maxLaps: 1);
      final r = short.matchRegulation(_solo(_m([2, 1])), _solo(_m([1, 2])));
      expect(r.tied, isTrue);
      final w = short.matchRegulation(_solo(_m([2, 2])), _solo(_m([1, 2])));
      expect(w.winner, 0);
    });
  });

  group('Survival', () {
    final cfg = _base.copyWith(
      roundEnd: RoundEnd.survival,
      survivalLives: 2,
      maxLaps: 3,
    );

    test('putt until made; out on the last life', () {
      // A clears both (1 miss on S2). B: 1 miss on S1, out on S2.
      final a = _m([2, 2], putts: [2, 3]);
      final b = _m([2, 0], putts: [3, 1]);
      final r = cfg.matchRegulation(_solo(a), _solo(b));
      expect(r.decided, isTrue);
      expect(r.winner, 0);
      expect(r.stations, 2);
    });
  });

  group('Time', () {
    final cfg = _base.copyWith(roundEnd: RoundEnd.time);

    test('lower time wins once both are final', () {
      final r = cfg.matchRegulation(
        _solo(_m([2, 2], time: 50000)),
        _solo(_m([2, 2], time: 40000)),
      );
      expect(r.winner, 1);
    });

    test('open while a clock can still change', () {
      final MatchMember running = (
        hits: [2, 2],
        putts: [2, 2],
        masks: null,
        timeMs: 1,
        timeFinal: false,
        timeUpEnd: null,
      );
      final r = cfg.matchRegulation(_solo(running), _solo(_m([2, 2])));
      expect(r.decided, isFalse);
    });

    test('equal time is a tie', () {
      final r = cfg.matchRegulation(
        _solo(_m([2, 2], time: 1000)),
        _solo(_m([2, 2], time: 1000)),
      );
      expect(r.tied, isTrue);
    });
  });

  group('hit percentage settles a level regulation', () {
    test('HORSE: out on the same station, more hits wins', () {
      final cfg = _base.copyWith(
        roundEnd: RoundEnd.survival,
        survivalLivesStyle: SurvivalLivesStyle.word,
        survivalPutting: SurvivalPutting.fixedPutts,
        horseWord: 'PIG',
        maxLaps: 3,
      );
      // Both reach 3 misses on S2 (PIG): A makes 1 of 4, B 2 of 5.
      final r = cfg.matchRegulation(
        _solo(_m([0, 1])),
        _solo(_m([1, 1], putts: [2, 3])),
      );
      expect(r.decided, isTrue);
      expect(r.winner, 1);
    });

    test('Time: equal time, the higher percentage wins', () {
      final cfg = _base.copyWith(roundEnd: RoundEnd.time);
      final r = cfg.matchRegulation(
        _solo(_m([2, 1], time: 1000)),
        _solo(_m([2, 2], time: 1000)),
      );
      expect(r.winner, 1);
    });

    test('equal percentage stays a tie for the tie-break', () {
      final cfg = _base.copyWith(roundEnd: RoundEnd.time);
      final r = cfg.matchRegulation(
        _solo(_m([2, 1], time: 1000)),
        _solo(_m([1, 2], time: 1000)),
      );
      expect(r.tied, isTrue);
    });
  });

  group('tie-break', () {
    test('totals after each station both finished', () {
      final level = MatchRules.tieBreak(
        hitsA: [1],
        puttsA: [2],
        hitsB: [1],
        puttsB: [2],
        putts: 2,
      );
      expect(level.winner, isNull);
      expect(level.stations, 2);
      final won = MatchRules.tieBreak(
        hitsA: [1, 2],
        puttsA: [2, 2],
        hitsB: [1, 1],
        puttsB: [2, 2],
        putts: 2,
      );
      expect(won.winner, 0);
      expect(won.stations, 2);
    });

    test('waits for both sides', () {
      final r = MatchRules.tieBreak(
        hitsA: [2],
        puttsA: [2],
        hitsB: [],
        puttsB: [],
        putts: 2,
      );
      expect(r.winner, isNull);
      expect(r.stations, 1);
    });
  });
}
