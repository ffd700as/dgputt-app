import 'dart:math';

import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/screens/league/views/event/views/register_score/components/first_last_putts.dart';
import 'package:dgputt/utils/custom_game_session.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  int now = 0;
  setUp(() => now = 1000);

  StationDef st(
    int i, {
    int putts = 5,
    int weight = 1,
    StationPointsRules points = const StationPointsRules(),
  }) => StationDef(
    key: 'S$i',
    distanceIndex: i,
    putts: putts,
    weight: weight,
    points: points,
  );

  final FormatConfig base = FormatConfig.starter(name: 'Mine')
      .copyWith(saveToStats: true, stations: [st(1), st(2)]);

  CustomGameSession play(FormatConfig cfg) {
    expect(cfg.validate(), isNull);
    return CustomGameSession(cfg, now: () => now);
  }

  group('score', () {
    test('every station once', () {
      final s = play(base)
        ..enter(3)
        ..enter(5);
      expect(s.finished, isTrue);
      expect(s.points, 8);
      expect(s.statsRound!.score, 8);
      expect(s.statsRound!.incomplete, isFalse);
    });

    test('rounds play through all the stations again', () {
      final s = play(base.copyWith(rounds: 3));
      expect(s.config.maxPoints, 30);
      for (int i = 0; i < 6; i++) {
        expect(s.finished, isFalse);
        expect((s.round, s.roundStart), (i ~/ 2 + 1, i ~/ 2 * 2));
        expect(s.station.distanceIndex, i % 2 + 1);
        s.enter(4);
      }
      expect(s.finished, isTrue);
      expect(s.points, 24);
      final saved = s.statsRound!;
      expect((saved.score, saved.hits, saved.putts), (24, 24, 30));
      expect((saved.puttsPerDst[1], saved.puttsPerDst[2]), (15, 15));
      expect((saved.details['format']! as Map)['rounds'], 3);
    });

    test('rounds draw random distances anew', () {
      final s = CustomGameSession(
        base.copyWith(
          rounds: 40,
          stations: [st(1).copyWith(maxDistanceIndex: 4)],
        ),
        random: Random(1),
      );
      final seen = <int>{};
      while (!s.finished) {
        seen.add(s.station.distanceIndex!);
        s.enter(1);
      }
      expect(seen, {1, 2, 3, 4});
    });

    test('rounds do not touch by makes or a time limit', () {
      final byMakes = base.copyWith(
        rounds: 3,
        stationOrder: StationOrder.byMakes,
        byMakesAttempts: 4,
        stations: [for (int i = 0; i < 6; i++) st(i)],
      );
      final s = play(byMakes);
      for (int i = 0; i < 4; i++) {
        s.enter(5);
      }
      expect(s.finished, isTrue);
      expect(byMakes.unrolled, same(byMakes));
      expect(play(base.copyWith(rounds: 3, timeLimitSeconds: 60)).rounds, 1);
    });

    test('escalating points and bonuses count as in stations', () {
      final s = play(
        base.copyWith(
          stations: [
            st(
              1,
              points: const StationPointsRules(
                scoring: StationScoring.escalating,
              ),
            ),
            st(
              2,
              points: const StationPointsRules(
                firstBonus: StationBonus(enabled: true, points: 2),
                allBonus: StationBonus(enabled: true, points: 5),
              ),
            ),
          ],
        ),
      );
      expect(s.puttOrderRules, isNull);
      s.enter(4);
      expect(s.points, 10);
      expect(s.puttOrderRules, isNotNull);
      const first = FirstLastPutts(first: true, last: false);
      expect(s.problemWith(0, first), isNotNull);
      s.enter(3, marked: first);
      expect(s.points, 15);
      expect(s.statsRound!.details['madePerSequence'], isNotNull);
      s
        ..undo()
        ..enter(5);
      expect(s.points, 10 + 5 + 2 + 5);
    });

    test('by makes picks the next station', () {
      final s = play(
        base.copyWith(
          stationOrder: StationOrder.byMakes,
          byMakesAttempts: 5,
          stations: [for (int i = 0; i < 3; i++) st(i, putts: 2)],
        ),
      );
      expect(s.stationIndex, 2);
      s.enter(0);
      expect(s.stationIndex, 0);
      s.enter(1);
      expect(s.stationIndex, 1);
      for (int i = 0; i < 3; i++) {
        s.enter(2);
      }
      expect(s.finished, isTrue);
    });
  });

  group('target score', () {
    final target = base.copyWith(
      roundEnd: RoundEnd.targetScore,
      targetScore: 12,
      maxLaps: 2,
    );

    test('repeats the stations until the target', () {
      final s = play(target)
        ..enter(5)
        ..enter(4);
      expect(s.finished, isFalse);
      expect(s.lap, 2);
      s.enter(3);
      expect(s.finished, isTrue);
      expect(s.statsRound!.score, 3);
      expect(s.statsRound!.incomplete, isFalse);
    });

    test('out of laps is not a result', () {
      final s = play(target);
      for (int i = 0; i < 4; i++) {
        s.enter(1);
      }
      expect(s.finished, isTrue);
      expect(s.statsRound!.incomplete, isTrue);
    });

    test('exact: fewer putts near the target, too many scores nothing', () {
      final s = play(
        target.copyWith(targetExact: true, stations: [st(1), st(2, weight: 2)]),
      )..enter(5);
      expect(s.puttsNow, 4);
      s.enter(4);
      expect(s.points, 5);
      s.enter(5);
      expect(s.points, 10);
      expect(s.puttsNow, 1);
      s.enter(1);
      expect(s.points, 12);
      expect(s.finished, isTrue);
    });
  });

  group('survival', () {
    final survival = base.copyWith(
      roundEnd: RoundEnd.survival,
      survivalLivesStyle: SurvivalLivesStyle.count,
      survivalLives: 3,
      survivalPutting: SurvivalPutting.fixedPutts,
      stations: [st(1, putts: 3)],
      maxLaps: FormatConfig.unlimitedLaps,
    );

    test('every miss costs a life', () {
      final s = play(survival)..enter(2);
      expect(s.livesLeft, 2);
      expect(s.livesLost(0), 2);
      s.enter(1);
      expect(s.finished, isTrue);
      expect(s.statsRound!.score, 2);
      expect(s.statsRound!.incomplete, isFalse);
      s.undo();
      expect(s.livesLeft, 2);
    });

    test('make them all: misses on the way are entered', () {
      final s = play(
        survival.copyWith(survivalPutting: SurvivalPutting.makeAll),
      )..enterMisses(2);
      expect(s.livesLeft, 1);
      expect(s.putts, [5]);
      s.enterMisses(1, made: 2);
      expect(s.finished, isTrue);
      expect(s.made, 5);
      expect(s.missed, 3);
    });

    test('lose missed putts: one putt per life left', () {
      final s = play(
        survival.copyWith(survivalPutting: SurvivalPutting.losePutts),
      );
      expect(s.puttsNow, 3);
      s.enter(2);
      expect(s.puttsNow, 2);
      s.enter(0);
      expect(s.finished, isTrue);
    });

    test('increasing distance steps out every time', () {
      final s = play(survival.copyWith(survivalIncreasing: true))..enter(3);
      expect(s.station.distanceIndex, 2);
      s.enter(3);
      expect(s.station.distanceIndex, 3);
    });

    test('getting through the last lap finishes', () {
      final s = play(survival.copyWith(maxLaps: 1))..enter(3);
      expect(s.finished, isTrue);
      expect(s.statsRound!.incomplete, isFalse);
    });
  });

  group('time', () {
    final time = base.copyWith(
      roundEnd: RoundEnd.time,
      timeMode: TimeMode.perStation,
      missPenaltySeconds: 5,
    );

    test('a clock per station, plus a penalty per miss', () {
      final s = play(time);
      expect(s.needsStart, isTrue);
      s.startClock();
      expect(s.needsStop, isTrue);
      now += 10000;
      s.stopClock();
      now += 60000;
      s.enter(4);
      expect(s.needsStart, isTrue);
      expect(s.timeAt(0), 10000);
      s.startClock();
      now += 20000;
      s
        ..stopClock()
        ..enter(5);
      expect(s.finished, isTrue);
      expect(s.timeMs, 30000);
      expect(s.statsRound!.score, 35);
    });

    test('one clock runs through every round', () {
      final s = play(time.copyWith(rounds: 2, timeMode: TimeMode.continuous))
        ..startClock();
      for (int i = 0; i < 4; i++) {
        expect(s.needsStop, i == 3);
        now += 10000;
        if (i == 3) s.stopClock();
        s.enter(5);
      }
      expect(s.finished, isTrue);
      expect(s.statsRound!.score, 40);
    });

    test('taking a station back keeps its time', () {
      final s = play(time)..startClock();
      now += 10000;
      s
        ..stopClock()
        ..enter(4)
        ..undo();
      expect(s.needsStart, isFalse);
      s.enter(5);
      expect(s.timeAt(0), 10000);
    });

    test('taking back a started clock starts the station again', () {
      final s = play(time)..startClock();
      now += 10000;
      s.undo();
      expect(s.needsStart, isTrue);
      expect(s.isFresh, isTrue);
    });

    test('one clock runs until the last station', () {
      final s = play(time.copyWith(timeMode: TimeMode.continuous))
        ..startClock();
      now += 10000;
      expect(s.needsStop, isFalse);
      s.enter(5);
      now += 5000;
      expect(s.needsStop, isTrue);
      s.stopClock();
      now += 9000;
      s.enter(5);
      expect(s.timeMs, 15000);
      s
        ..undo()
        ..undo()
        ..enter(4)
        ..enter(5);
      expect(s.timeMs, 15000);
      expect([s.timeAt(0), s.timeAt(1)], [10000, 5000]);
      expect(s.resultMs, 20000);
    });
  });

  group('time limit', () {
    final limit = base.copyWith(
      roundEnd: RoundEnd.allStations,
      timeLimitSeconds: 60,
    );

    test('the station putted at the buzzer counts, nothing after it', () {
      final s = play(limit)..startClock();
      for (int i = 0; i < 2; i++) {
        now += 25000;
        s.enter(3);
      }
      expect(s.lap, 2);
      now += 25000;
      expect(s.timeIsUp, isTrue);
      s.stopClock();
      expect(s.finished, isFalse);
      s.enter(2);
      expect(s.finished, isTrue);
      expect(s.points, 8);
      expect(s.statsRound!.score, 8);
      // Corrected after the buzzer, all three stations still count.
      s
        ..undo()
        ..undo()
        ..enter(5);
      expect(s.finished, isFalse);
      s.enter(5);
      expect(s.finished, isTrue);
      expect(s.points, 13);
    });
  });

  group('gauntlet', () {
    final gauntlet = base.copyWith(
      roundEnd: RoundEnd.gauntlet,
      gauntletRoute: GauntletRoute.oneWay,
      gauntletAfterMiss: GauntletMiss.backOne,
      stations: [for (int i = 0; i < 3; i++) st(i, putts: 2)],
    );

    test('clear a station to move on, miss and go back', () {
      final s = play(gauntlet)..enter(2);
      expect(s.stationIndex, 1);
      s.enter(0);
      expect(s.stationIndex, 0);
      for (int i = 0; i < 3; i++) {
        s.enter(2);
      }
      expect(s.finished, isTrue);
      expect(s.statsRound!.score, 10);
      expect(s.statsRound!.incomplete, isFalse);
    });

    test('out of attempts is not a result', () {
      final s = play(gauntlet.copyWith(gauntletMaxAttempts: 10));
      while (!s.finished) {
        s.enter(1);
      }
      expect(s.played, 10);
      expect(s.statsRound!.incomplete, isTrue);
    });
  });

  group('chosen distances', () {
    final cfg = base.copyWith(
      stations: [st(1).copyWith(choosesDistance: true), st(2)],
      rounds: 2,
    );

    test('are asked for every time, before a score counts', () {
      final s = play(cfg);
      expect(s.needsDistance, isTrue);
      s.enter(5);
      expect(s.played, 0);
      s
        ..chooseDistance(7)
        ..enter(4);
      expect(s.needsDistance, isFalse);
      s.enter(5);
      expect(s.needsDistance, isTrue);
      expect(s.stationNumber, 1);
      s
        ..chooseDistance(3)
        ..enter(2)
        ..enter(5);
      expect(s.finished, isTrue);
      final saved = s.statsRound!;
      expect(
        [
          for (final d in [1, 2, 3, 7]) saved.hitsPerDst[d],
        ],
        [0, 10, 2, 4],
      );
      expect(saved.details['distancePerSequence'], [7, 2, 3, 2]);
    });

    test('are taken back before the station before', () {
      final s = play(
        cfg.copyWith(
          stations: [
            for (int i = 1; i < 3; i++) st(i).copyWith(choosesDistance: true),
          ],
        ),
      );
      expect(s.canUndo, isFalse);
      s.chooseDistance(7);
      expect((s.canUndo, s.isFresh), (true, true));
      s
        ..enter(4)
        ..chooseDistance(5)
        ..undo();
      expect((s.needsDistance, s.played), (true, 1));
      s.undo();
      expect((s.needsDistance, s.played), (false, 0));
      expect(s.station.distanceIndex, 7);
      s.undo();
      expect((s.needsDistance, s.canUndo), (true, false));
    });

    test('come before the clock', () {
      final s = play(
        cfg.copyWith(
          roundEnd: RoundEnd.time,
          timeMode: TimeMode.perStation,
          rounds: 1,
        ),
      )..chooseDistance(4);
      expect(s.needsStart, isTrue);
      s
        ..startClock()
        ..undo();
      expect((s.needsDistance, s.running), (false, false));
      s.undo();
      expect(s.needsDistance, isTrue);
    });
  });

  group('random distances', () {
    StationDef random(int i, int min, int max) =>
        st(i).copyWith(distanceIndex: min, maxDistanceIndex: max);

    test('are drawn from the whole range, both ends included', () {
      final cfg = base.copyWith(stations: [random(1, 2, 5)]);
      final drawn = {
        for (int seed = 0; seed < 200; seed++)
          CustomGameSession(cfg, random: Random(seed)).station.distanceIndex,
      };
      expect(drawn, {2, 3, 4, 5});
    });

    test('stay the same until the station is entered, also after undo', () {
      final cfg = base.copyWith(
        stations: [for (int i = 1; i <= 8; i++) random(i, 0, 11)],
      );
      final s = play(cfg);
      final first = s.station.distanceIndex;
      expect(s.station.distanceIndex, first);
      s.enter(3);
      final second = s.station.distanceIndex;
      s.undo();
      expect(s.station.distanceIndex, first);
      s.enter(5);
      expect(s.station.distanceIndex, second);
    });

    test('are drawn again every lap', () {
      final s = play(
        base.copyWith(
          roundEnd: RoundEnd.targetScore,
          targetScore: 999,
          maxLaps: FormatConfig.unlimitedLaps,
          stations: [random(1, 0, 11)],
        ),
      );
      final drawn = <int?>{};
      for (int i = 0; i < 30; i++) {
        drawn.add(s.station.distanceIndex);
        s.enter(1);
      }
      expect(drawn.length, greaterThan(1));
    });

    test('count in the statistics where they were putted', () {
      final s = play(base.copyWith(stations: [random(1, 0, 11), st(2)]));
      final drawn = s.station.distanceIndex!;
      s
        ..enter(3)
        ..enter(4);
      final stats = s.statsRound!;
      final putts = List<int>.filled(FormatConfig.standardDistanceCount, 0);
      putts[drawn] += 5;
      putts[2] += 5;
      expect(stats.puttsPerDst, putts);
      expect(stats.details['distancePerSequence'], [drawn, 2]);
    });

    test('in a gauntlet follow the station', () {
      final s = play(
        base.copyWith(
          roundEnd: RoundEnd.gauntlet,
          gauntletRoute: GauntletRoute.oneWay,
          stations: [random(1, 0, 3), random(2, 8, 11)],
        ),
      );
      expect(s.station.distanceIndex, lessThanOrEqualTo(3));
      s.enter(5);
      expect(s.station.distanceIndex, greaterThanOrEqualTo(8));
      s
        ..undo()
        ..enter(0);
      expect(s.station.distanceIndex, lessThanOrEqualTo(3));
    });
  });
}
