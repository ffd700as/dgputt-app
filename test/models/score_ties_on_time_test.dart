import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/match_rules.dart';
import 'package:flutter_test/flutter_test.dart';

/// Score on 2 stations of 2 putts, equal scores settled on time.
const _cfg = FormatConfig(
  id: 'custom',
  name: 'T',
  version: 1,
  stations: [
    StationDef(key: 'S1', putts: 2),
    StationDef(key: 'S2', putts: 2),
  ],
  scoreTiesOnTime: true,
  timeMode: TimeMode.continuous,
);

MatchSide _solo(List<int> hits, int timeMs, {bool timeFinal = true}) =>
    MatchSide(
      members: [
        (
          hits: hits,
          putts: List<int>.filled(hits.length, 2),
          masks: null,
          timeMs: timeMs,
          timeFinal: timeFinal,
          timeUpEnd: null,
        ),
      ],
      doubles: false,
    );

void main() {
  test('only Score with the option is timed; no miss penalty', () {
    expect(_cfg.isScoreTiesOnTime, isTrue);
    expect(_cfg.isTimed, isTrue);
    expect(_cfg.isTimeRound, isFalse);
    expect(_cfg.isContinuousTime, isTrue);
    expect(_cfg.adjustedTimeMs(30000, 4), 30000);
    final off = _cfg.copyWith(scoreTiesOnTime: false);
    expect(off.isTimed, isFalse);
    final horse = _cfg.copyWith(
      roundEnd: RoundEnd.survival,
      survivalLivesStyle: SurvivalLivesStyle.word,
      survivalPutting: SurvivalPutting.fixedPutts,
    );
    expect(horse.isTimed, isFalse);
  });

  test('saved and read back', () {
    final back = FormatConfig.fromJson(_cfg.toJson());
    expect(back.scoreTiesOnTime, isTrue);
    expect(back.timeMode, TimeMode.continuous);
  });

  group('ranking', () {
    int key(int points, int ms, {bool timeFinal = true}) => _cfg
        .scoreTimeRankValue(points: points, timeFinal: timeFinal, timeMs: ms);

    test('score first, then the lower time', () {
      expect(key(10, 90000) > key(9, 1000), isTrue);
      expect(key(10, 40000) > key(10, 50000), isTrue);
      expect(key(10, 0, timeFinal: false) < key(10, 99000), isTrue);
    });

    test('summed over rounds: points, then total time', () {
      // A: 10 + 10 in 60 s + 60 s; B: 10 + 10 in 50 s + 80 s.
      final int a = key(10, 60000) + key(10, 60000);
      final int b = key(10, 50000) + key(10, 80000);
      expect(a > b, isTrue);
      // An untimed round never costs a whole point.
      expect(key(11, 0, timeFinal: false) + key(10, 60000) > b, isTrue);
    });
  });

  group('bracket', () {
    test('more points wins regardless of time', () {
      final r = _cfg.matchRegulation(
        _solo([2, 2], 90000),
        _solo([2, 1], 10000),
      );
      expect(r.winner, 0);
    });

    test('equal points: the lower time wins', () {
      final r = _cfg.matchRegulation(
        _solo([2, 1], 40000),
        _solo([1, 2], 30000),
      );
      expect(r.winner, 1);
    });

    test('equal points and time goes to tie-break', () {
      final r = _cfg.matchRegulation(
        _solo([2, 1], 30000),
        _solo([1, 2], 30000),
      );
      expect(r.tied, isTrue);
    });

    test('open until both clocks stop', () {
      final r = _cfg.matchRegulation(
        _solo([2, 2], 30000, timeFinal: false),
        _solo([1, 2], 30000),
      );
      expect(r.decided, isFalse);
    });
  });
}
