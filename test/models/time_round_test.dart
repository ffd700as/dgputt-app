import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:flutter_test/flutter_test.dart';

const _cfg = FormatConfig(
  id: 'custom',
  name: 'T',
  version: 1,
  stations: [
    StationDef(key: 'S1', putts: 3),
    StationDef(key: 'S2', putts: 3),
  ],
  roundEnd: RoundEnd.time,
  missPenaltySeconds: 5,
);

void main() {
  test('Time plays every station once, without laps', () {
    expect(_cfg.isTimeRound, isTrue);
    expect(_cfg.isCyclingRound, isFalse);
    expect(_cfg.maxSequences, 2);
    expect(_cfg.isContinuousTime, isFalse);
    expect(
      _cfg.copyWith(timeMode: TimeMode.continuous).isContinuousTime,
      isTrue,
    );
  });

  test('score is the putts made: station points and bonuses do not apply', () {
    const weighted = FormatConfig(
      id: 'custom',
      name: 'T',
      version: 1,
      stations: [
        StationDef(
          key: 'S1',
          putts: 3,
          weight: 3,
          points: StationPointsRules(
            allBonus: StationBonus(enabled: true, points: 5),
          ),
        ),
        StationDef(key: 'S2', putts: 3, weight: 2),
      ],
      roundEnd: RoundEnd.time,
    );
    expect(weighted.onePointPerHit, isTrue);
    expect(weighted.roundPoints([3, 2]), 5);
    // The same stations under Score keep their points.
    expect(
      weighted.copyWith(roundEnd: RoundEnd.allStations).roundPoints([3, 2]),
      3 * 3 + 5 + 2 * 2,
    );
  });

  test('each missed putt adds the penalty', () {
    expect(_cfg.adjustedTimeMs(60000, 0), 60000);
    expect(_cfg.adjustedTimeMs(60000, 3), 75000);
    expect(
      _cfg.copyWith(missPenaltySeconds: 0).adjustedTimeMs(60000, 3),
      60000,
    );
  });

  test('ranking: finished first, then the lower adjusted time', () {
    final int fast = _cfg.timeRankValue(
      finished: true,
      timeMs: 50000,
      misses: 2,
      points: 4,
    ); // 60 s
    final int slowClean = _cfg.timeRankValue(
      finished: true,
      timeMs: 58000,
      misses: 0,
      points: 6,
    ); // 58 s
    final int unfinished = _cfg.timeRankValue(
      finished: false,
      timeMs: 10000,
      misses: 0,
      points: 6,
    );
    expect(slowClean, greaterThan(fast), reason: 'misses cost 5 s each');
    expect(fast, greaterThan(unfinished));
  });

  test('times read as m:ss.t, and h:mm:ss from an hour', () {
    expect(LeagueEventProvider.formatTime(0), '0:00.0');
    expect(LeagueEventProvider.formatTime(65432), '1:05.4');
    expect(LeagueEventProvider.formatTime(3723000), '1:02:03');
  });

  test('Time settings survive a JSON round trip; old formats are Score', () {
    final back = FormatConfig.fromJson(
      _cfg
          .copyWith(timeMode: TimeMode.continuous, missPenaltySeconds: 10)
          .toJson(),
    );
    expect(back.roundEnd, RoundEnd.time);
    expect(back.timeMode, TimeMode.continuous);
    expect(back.missPenaltySeconds, 10);
    expect(RoundEnd.allStations.label, 'Score');
    expect(
      FormatConfig.fromJson({
        'stations': [
          {'key': 'S1', 'putts': 2},
        ],
      }).roundEnd,
      RoundEnd.allStations,
    );
  });
}
