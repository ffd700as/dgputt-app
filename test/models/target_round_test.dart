import 'package:dgputt/models/format_config.dart';
import 'package:flutter_test/flutter_test.dart';

/// 3 stations of 2 putts, 1 point per hit; target 10 in at most 2 laps.
const _cfg = FormatConfig(
  id: 'custom',
  name: 'T',
  version: 1,
  stations: [
    StationDef(key: 'S1', putts: 2),
    StationDef(key: 'S2', putts: 2),
    StationDef(key: 'S3', putts: 2, weight: 2),
  ],
  roundEnd: RoundEnd.targetScore,
  targetScore: 10,
  maxLaps: 2,
);

List<int> _putts(int n) => List<int>.filled(n, 2);

void main() {
  test('stations repeat from S1 after the last one', () {
    expect(
      [for (int i = 0; i < 7; i++) _cfg.stationIndexForSequence(i)],
      [0, 1, 2, 0, 1, 2, 0],
    );
    expect(_cfg.maxSequences, 6);
    expect(_cfg.lapForSequence(3), 2);
  });

  test('all-stations rounds keep the old mapping and lap limit', () {
    final plain = _cfg.copyWith(roundEnd: RoundEnd.allStations);
    expect(plain.maxSequences, 3);
    expect(plain.stationIndexForSequence(5), 2);
  });

  test('points repeat per station on later laps', () {
    // S1 2, S2 2, S3 2x2=4, S1 again 1 = 9.
    expect(_cfg.roundPoints([2, 2, 2, 1]), 9);
  });

  test('progress stops at the station that reaches the target', () {
    // 2 + 2 + 4 = 8, then S1 again +2 = 10 at the 4th station.
    final p = _cfg.targetProgress([2, 2, 2, 2, 2], _putts(5));
    expect(p.reached, isTrue);
    expect(p.reachedAt, 4);
    expect(p.points, 10);
    expect(p.complete, isTrue);
    expect(p.stationsToShow, 4);
    expect(p.isDoneBefore(4), isTrue);
    expect(p.isDoneBefore(3), isFalse);
  });

  test('not reached yet: shows the next station to play', () {
    final p = _cfg.targetProgress([1, 1], _putts(2));
    expect(p.reached, isFalse);
    expect(p.complete, isFalse);
    expect(p.entered, 2);
    expect(p.stationsToShow, 3);
  });

  test('lap limit used up without reaching the target ends the round', () {
    final p = _cfg.targetProgress(List<int>.filled(6, 0), _putts(6));
    expect(p.reached, isFalse);
    expect(p.complete, isTrue);
    expect(p.stationsToShow, 6);
  });

  test('a station is only counted once its putts are entered', () {
    final p = _cfg.targetProgress([2, 2], [2, 1]);
    expect(p.entered, 1);
    expect(p.points, 2);
  });

  test('ranking: fewer stations first, then more points, then not reached', () {
    final fast = _cfg.targetProgress([2, 2, 2, 2], _putts(4)); // 4 st, 10
    final fastMore = _cfg.targetProgress([2, 2, 2, 2], _putts(4));
    final slow = _cfg.targetProgress([2, 1, 2, 1, 2], _putts(5)); // 5 st
    final short = _cfg.targetProgress(List<int>.filled(6, 1), _putts(6));
    expect(slow.reachedAt, 5);
    expect(short.reached, isFalse);
    final int a = _cfg.targetRankValue(fast);
    final int b = _cfg.targetRankValue(slow);
    final int c = _cfg.targetRankValue(short);
    expect(a, greaterThan(b));
    expect(b, greaterThan(c));
    expect(_cfg.targetRankValue(fastMore), a);
  });

  test('round end settings survive a JSON round trip', () {
    final back = FormatConfig.fromJson(_cfg.toJson());
    expect(back.roundEnd, RoundEnd.targetScore);
    expect(back.targetScore, 10);
    expect(back.maxLaps, 2);
  });

  test('formats saved before round end existed play all stations', () {
    final cfg = FormatConfig.fromJson({
      'stations': [
        {'key': 'S1', 'putts': 2},
      ],
    });
    expect(cfg.roundEnd, RoundEnd.allStations);
    expect(cfg.isTargetRound, isFalse);
  });

  group('the group round ends where the first player reaches the target', () {
    test('a player behind still plays up to the end station', () {
      // Group ended on station 4; this player has played 2.
      final p = _cfg.targetProgress([1, 1], _putts(2), endAt: 4);
      expect(p.complete, isFalse);
      expect(p.stationsToShow, 3);
      expect(p.isDoneBefore(2), isFalse);
    });

    test(
      'finishing the end station completes the round without the target',
      () {
        final p = _cfg.targetProgress([1, 1, 1, 1], _putts(4), endAt: 4);
        expect(p.reached, isFalse);
        expect(p.complete, isTrue);
        expect(p.isDoneBefore(4), isTrue);
      },
    );

    test('stations after the end station are not counted', () {
      // Would reach 10 at station 5 alone, but the group ended on 4.
      final p = _cfg.targetProgress([2, 1, 2, 2, 2], _putts(5), endAt: 4);
      expect(p.points, 2 + 1 + 4 + 2);
      expect(p.reached, isFalse);
      expect(p.entered, 4);
    });

    test('the player who ended it reached the target on that station', () {
      final p = _cfg.targetProgress([2, 2, 2, 2], _putts(4), endAt: 4);
      expect(p.reachedAt, 4);
      expect(
        _cfg.targetRankValue(p),
        greaterThan(
          _cfg.targetRankValue(
            _cfg.targetProgress([1, 1, 1, 1], _putts(4), endAt: 4),
          ),
        ),
      );
    });
  });

  group('doubles: a team reaches the target together', () {
    ({List<int> hits, List<int> putts, List<int>? masks}) member(
      List<int> hits,
    ) => (hits: hits, putts: _putts(hits.length), masks: null);

    test('partners add up: 2 + 2, 2 + 2, then 2 + 2 reaches 10 on S2', () {
      // S1: 2 + 2 = 4, S2: 2 + 2 = 8 ... neither alone has 10 by station 3.
      final at = _cfg.teamReachedAt([
        member([2, 2, 1]),
        member([2, 2, 1]),
      ]);
      // S3 is worth 2 per hit: 4 + 4 + (2 + 2) = 12 >= 10 at station 3.
      expect(at, 3);
      expect(_cfg.targetProgress([2, 2, 1], _putts(3)).reached, isFalse);
    });

    test('a station only counts once both partners have played it', () {
      final at = _cfg.teamReachedAt([
        member([2, 2, 2]),
        (hits: [2, 2], putts: _putts(2), masks: null),
      ]);
      expect(at, isNull);
    });

    test('a one-player team counts double', () {
      // Alone: 2, 2, then S3 at 2 pts = 4. Doubled: 4, 8, 16, so the
      // target of 10 falls on station 3, and 2 stations (8) fall short.
      expect(
        _cfg.teamReachedAt([
          member([2, 2, 2]),
        ]),
        3,
      );
      expect(
        _cfg.teamReachedAt([
          member([2, 2]),
        ]),
        isNull,
      );
    });

    test('nothing past the end station is looked at', () {
      expect(
        _cfg.teamReachedAt([
          member([2, 2, 2]),
          member([2, 2, 2]),
        ], limit: 2),
        isNull,
      );
    });
  });

  group('max laps', () {
    test('20 laps', () {
      final cfg = _cfg.copyWith(maxLaps: 20);
      expect(cfg.hasLapLimit, isTrue);
      expect(cfg.maxSequences, 3 * 20);
    });

    test('no limit keeps going far past any real round', () {
      final cfg = _cfg.copyWith(maxLaps: FormatConfig.unlimitedLaps);
      expect(cfg.hasLapLimit, isFalse);
      expect(cfg.maxSequences, 3 * FormatConfig.unlimitedLapCap);
      // Not reached after 7 laps: still going, nothing forced to end.
      final p = cfg.targetProgress(
        List<int>.filled(21, 0),
        List<int>.filled(21, 2),
      );
      expect(p.complete, isFalse);
      expect(p.stationsToShow, 22);
    });

    test('saved values load as a choice', () {
      expect(FormatConfig.cleanMaxLaps(0), FormatConfig.unlimitedLaps);
      expect(FormatConfig.cleanMaxLaps(20), 20);
      expect(FormatConfig.cleanMaxLaps(15), 20);
      expect(FormatConfig.cleanMaxLaps(7), 7);
      expect(FormatConfig.cleanMaxLaps(null), 3);
      for (final int laps in [0, 20]) {
        final back = FormatConfig.fromJson(
          _cfg.copyWith(maxLaps: laps).toJson(),
        );
        expect(back.maxLaps, laps);
      }
    });
  });
}
