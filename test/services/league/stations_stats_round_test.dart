import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/round.dart';
import 'package:dgputt/services/league/stations/stations_stats_round.dart';
import 'package:dgputt/utils/stations_round_label.dart';
import 'package:flutter_test/flutter_test.dart';

FormatConfig _cfg(
  RoundEnd end, {
  List<(int, int)> stations = const [(1, 3), (4, 2)],
}) => FormatConfig(
  id: 'custom',
  name: 'Friday',
  version: 1,
  distanceMode: StationDistanceMode.standard,
  roundEnd: end,
  saveToStats: true,
  stations: [
    for (final (int dst, int putts) in stations)
      StationDef(key: 'S$dst$putts', distanceIndex: dst, putts: putts),
  ],
);

StationsStatsRound? _build(
  FormatConfig cfg,
  List<int> hits,
  List<int> putts, {
  int? timeMs,
  bool teamResult = false,
}) => StationsStatsRound.from(
  cfg: cfg,
  round: Round(hitsPerSequence: hits, puttsPerSequence: putts),
  roundIndex: 0,
  progress: cfg.isCyclingRound ? cfg.targetProgress(hits, putts) : null,
  timeMs: timeMs,
  teamResult: teamResult,
);

void main() {
  test('score: points are the result, hits stay putts made', () {
    final base = _cfg(RoundEnd.allStations);
    final r = _build(
      base.copyWith(
        stations: [for (final s in base.stations) s.copyWith(weight: 10)],
      ),
      [2, 1],
      [3, 2],
    )!;
    expect((r.score, r.hits, r.putts), (30, 3, 5));
    expect((r.hitsPerDst[1], r.puttsPerDst[1]), (2, 3));
    expect((r.hitsPerDst[4], r.puttsPerDst[4]), (1, 2));
    expect(r.hitsPerDst, hasLength(12));
    expect(r.incomplete, isFalse);
  });

  test('stations at the same distance add up', () {
    final r = _build(
      _cfg(RoundEnd.allStations, stations: const [(2, 3), (2, 3)]),
      [1, 2],
      [3, 3],
    )!;
    expect((r.hitsPerDst[2], r.puttsPerDst[2]), (3, 6));
  });

  test('target: stations to reach it, laps added, nothing after counts', () {
    final r = _build(
      _cfg(RoundEnd.targetScore).copyWith(targetScore: 7),
      [3, 2, 3, 2],
      [3, 2, 3, 2],
    )!;
    expect((r.score, r.hits, r.putts), (3, 8, 8));
    expect((r.puttsPerDst[1], r.puttsPerDst[4]), (6, 2));
    expect(r.incomplete, isFalse);
  });

  test('target not reached is incomplete, the putts still count', () {
    final r = _build(_cfg(RoundEnd.targetScore), [1, 1], [3, 2])!;
    expect(r.incomplete, isTrue);
    expect(r.putts, 5);
  });

  test('survival: stations played, the one that ended it included', () {
    final r = _build(
      _cfg(
        RoundEnd.survival,
      ).copyWith(survivalPutting: SurvivalPutting.fixedPutts, survivalLives: 2),
      [3, 1, 2],
      [3, 2, 3],
    )!;
    expect((r.score, r.hits, r.putts), (3, 6, 8));
    expect(r.incomplete, isFalse);
  });

  test('survival: the last player still in has no result', () {
    final cfg = _cfg(RoundEnd.survival).copyWith(
      survivalPutting: SurvivalPutting.fixedPutts,
      survivalLives: 2,
      maxLaps: 2,
    );
    // The other player went out on station 2, which ended the round.
    StationsStatsRound build(List<int> hits, List<int> putts, int endAt) =>
        StationsStatsRound.from(
          cfg: cfg,
          round: Round(hitsPerSequence: hits, puttsPerSequence: putts),
          roundIndex: 0,
          progress: cfg.targetProgress(hits, putts, endAt: endAt),
        )!;
    final winner = build([3, 2], [3, 2], 2);
    expect((winner.putts, winner.incomplete), (5, true));
    final loser = build([2, 1], [3, 2], 2);
    expect((loser.score, loser.incomplete), (2, false));
    // Staying in to the lap limit is a full round.
    final full = build([3, 2, 3, 2], [3, 2, 3, 2], 4);
    expect((full.score, full.incomplete), (4, false));
  });

  test('survival: increasing distance stays at the longest', () {
    final r = _build(
      _cfg(RoundEnd.survival, stations: const [(10, 1)]).copyWith(
        survivalPutting: SurvivalPutting.fixedPutts,
        survivalIncreasing: true,
        survivalLives: 1,
        maxLaps: 10,
      ),
      [1, 1, 1, 0],
      [1, 1, 1, 1],
    )!;
    expect((r.puttsPerDst[10], r.puttsPerDst[11]), (1, 3));
  });

  test('time: whole seconds with the penalty, exact time kept', () {
    final r = _build(
      _cfg(RoundEnd.time).copyWith(missPenaltySeconds: 5),
      [3, 1],
      [3, 2],
      timeMs: 61600,
    )!;
    expect(r.score, 67);
    expect(r.details['timeMs'], 61600);
    expect(r.details['resultMs'], 66600);
  });

  test("gauntlet: putts taken, each attempt at the player's own station", () {
    // Miss all on S2, back to S1, then through.
    final r = _build(_cfg(RoundEnd.gauntlet), [3, 0, 3, 2], [3, 2, 3, 2])!;
    expect((r.score, r.hits), (10, 8));
    expect((r.puttsPerDst[1], r.puttsPerDst[4]), (6, 4));
    expect(r.incomplete, isFalse);
  });

  test('a shared team result is incomplete', () {
    expect(
      _build(
        _cfg(RoundEnd.targetScore).copyWith(targetScore: 5),
        [3, 2],
        [3, 2],
        teamResult: true,
      )!.incomplete,
      isTrue,
    );
  });

  test('nothing is saved without the option or without putts', () {
    final cfg = _cfg(RoundEnd.allStations);
    expect(_build(cfg.copyWith(saveToStats: false), [1, 1], [3, 2]), isNull);
    expect(_build(cfg, [0, 0], [0, 0]), isNull);
  });

  test('round lists show the result the way the format counts it', () {
    final time = stationsRoundLabel({
      'game': 'stations_time0abc',
      'score': 67,
      'stations': {'name': 'Friday'},
    })!;
    expect((time.format, time.value, time.label), ('Friday', '1:07', 'time'));
    expect(stationsRoundLabel({'game': 'twenty3', 'score': 4}), isNull);
  });
}
