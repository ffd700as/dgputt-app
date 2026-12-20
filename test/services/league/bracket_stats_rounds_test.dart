import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/services/league/bracket_match_rule_service.dart';
import 'package:dgputt/services/league/stations/bracket_stats_rounds.dart';
import 'package:dgputt/services/league/stations/stations_stats_round.dart';
import 'package:flutter_test/flutter_test.dart';

FormatConfig _cfg(RoundEnd end) => FormatConfig(
  id: 'custom',
  name: 'Friday',
  version: 1,
  distanceMode: StationDistanceMode.standard,
  roundEnd: end,
  saveToStats: true,
  stations: const [
    StationDef(key: 'A', distanceIndex: 1, putts: 3),
    StationDef(key: 'B', distanceIndex: 4, putts: 3),
  ],
);

Map<String, dynamic> _side(
  String uid,
  List<int> hits,
  List<int> putts, {
  List<int> tieBreak = const [],
}) => {
  'uid': uid,
  'sequences': hits,
  'puttsPerSequence': putts,
  'tieBreakSequences': tieBreak,
  'tieBreakPuttsPerSequence': [for (final _ in tieBreak) 3],
};

Map<String, StationsStatsRound> _match(
  FormatConfig cfg,
  Map<String, dynamic> a,
  Map<String, dynamic> b, {
  bool doubles = false,
  MatchTime Function(String uid, int misses)? timeFor,
  int Function(String uid)? clockMsFor,
}) => {
  for (final r in BracketStatsRounds().forMatch(
    cfg: cfg,
    side1: a,
    side2: b,
    doubles: doubles,
    roundIndex: 1,
    timeFor: timeFor,
    clockMsFor: clockMsFor,
  ))
    r.uid: r.stats,
};

void main() {
  test('score: both players count, the tie-break does not', () {
    final r = _match(
      _cfg(RoundEnd.allStations),
      _side('a', [3, 1], [3, 3], tieBreak: [3]),
      _side('b', [2, 2], [3, 3], tieBreak: [1]),
    );
    expect(r.keys, ['a', 'b']);
    expect((r['a']!.score, r['a']!.hits, r['a']!.putts), (4, 4, 6));
    expect((r['b']!.score, r['b']!.hits, r['b']!.putts), (4, 4, 6));
    expect(r.values.any((s) => s.incomplete), isFalse);
  });

  test('target: only the player who reached it has a result', () {
    final r = _match(
      _cfg(RoundEnd.targetScore).copyWith(targetScore: 5),
      _side('a', [3, 3], [3, 3]),
      // Played ahead: the third station is after the match ended.
      _side('b', [1, 1, 3], [3, 3, 3]),
    );
    expect((r['a']!.score, r['a']!.incomplete), (2, false));
    expect(r['b']!.incomplete, isTrue);
    expect(r['b']!.putts, 6);
  });

  test('survival: the player still in has no result', () {
    final r = _match(
      _cfg(
        RoundEnd.survival,
      ).copyWith(survivalPutting: SurvivalPutting.fixedPutts, survivalLives: 2),
      _side('a', [3, 3], [3, 3]),
      _side('b', [3, 1], [3, 3]),
    );
    expect((r['a']!.putts, r['a']!.incomplete), (6, true));
    expect((r['b']!.score, r['b']!.incomplete), (2, false));
  });

  test('survival: staying in to the lap limit is a result', () {
    final r = _match(
      _cfg(RoundEnd.survival).copyWith(
        survivalPutting: SurvivalPutting.fixedPutts,
        survivalLives: 3,
        maxLaps: 1,
      ),
      _side('a', [3, 3], [3, 3]),
      _side('b', [3, 2], [3, 3]),
    );
    expect(r.values.map((s) => s.incomplete), [false, false]);
  });

  test('time: whole seconds with the penalty', () {
    final r = _match(
      _cfg(RoundEnd.time).copyWith(missPenaltySeconds: 5),
      _side('a', [3, 2], [3, 3]),
      _side('b', [3, 3], [3, 3]),
      timeFor: (uid, misses) =>
          (ms: 60000 + misses * 5000, isFinal: uid == 'a', endAt: null),
      clockMsFor: (_) => 60000,
    );
    expect((r['a']!.score, r['a']!.incomplete), (65, false));
    // The clock never stopped.
    expect(r['b']!.incomplete, isTrue);
  });

  test('gauntlet: not finishing the route is no result', () {
    final r = _match(
      _cfg(RoundEnd.gauntlet),
      _side('a', [3, 3, 3], [3, 3, 3]),
      _side('b', [3, 0, 0, 0], [3, 3, 3, 3]),
    );
    // Done after two stations; the third is after the route.
    expect((r['a']!.score, r['a']!.incomplete), (6, false));
    expect((r['b']!.putts, r['b']!.incomplete), (12, true));
  });

  test('doubles: own putts each, a shared target is no result', () {
    Map<String, dynamic> team(String id, List<Map<String, dynamic>> m) => {
      'uid': id,
      'members': m,
    };
    final a = team('p1', [
      _side('a1', [3, 1], [3, 3]),
      _side('a2', [2, 2], [3, 3]),
    ]);
    final b = team('p2', [
      _side('b1', [1, 1], [3, 3]),
      _side('b2', [0, 1], [3, 3]),
    ]);
    final score = _match(_cfg(RoundEnd.allStations), a, b, doubles: true);
    expect(score.keys, ['a1', 'a2', 'b1', 'b2']);
    expect((score['a1']!.score, score['a1']!.incomplete), (4, false));

    final target = _match(
      _cfg(RoundEnd.targetScore).copyWith(targetScore: 8),
      a,
      b,
      doubles: true,
    );
    expect(target['a2']!.hits, 4);
    expect(target.values.every((s) => s.incomplete), isTrue);
  });

  test('nothing for a bye or with the option off', () {
    final a = _side('a', [3, 1], [3, 3]);
    expect(
      _match(_cfg(RoundEnd.allStations), a, _side('BYE', [], [])),
      isEmpty,
    );
    expect(
      _match(
        _cfg(RoundEnd.allStations).copyWith(saveToStats: false),
        a,
        _side('b', [1, 1], [3, 3]),
      ),
      isEmpty,
    );
  });

  group('stormputt', () {
    List<StormputtStatsRound> rounds(
      Map<String, dynamic> a,
      Map<String, dynamic> b, {
      bool doubles = false,
    }) => BracketStatsRounds().forStormputt(
      side1: a,
      side2: b,
      doubles: doubles,
      puttsPerStation: List<int>.filled(6, 3),
    );
    const List<int> all = [3, 3, 3, 3, 3, 3];

    test('both players count, on 5 to 10 m, without the tie-break', () {
      final out = rounds(
        _side('a', [3, 2, 1, 3, 0, 3], all, tieBreak: [3]),
        _side('b', [3, 2, 2, 2, 2, 1], all, tieBreak: [1]),
      );
      expect([for (final r in out) r.uid], ['a', 'b']);
      expect(out.first.hits, 12);
      expect(out.first.putts, 18);
      expect(out.first.hitsPerDst, [0, 3, 2, 1, 3, 0, 3, 0, 0, 0, 0, 0]);
      expect(out.first.puttsPerDst, [0, 3, 3, 3, 3, 3, 3, 0, 0, 0, 0, 0]);
    });

    test('doubles: each player gets their own putts', () {
      Map<String, dynamic> team(List<Map<String, dynamic>> members) => {
        'uid': 'team',
        'members': members,
      };
      final out = rounds(
        team([
          _side('a', all, all),
          _side('b', [1, 1, 1, 1, 1, 1], all),
        ]),
        team([
          _side('c', all, all),
          _side('d', [3], [3]),
        ]),
        doubles: true,
      );
      // d didn't finish.
      expect({for (final r in out) r.uid: r.hits}, {'a': 18, 'b': 6, 'c': 18});
    });

    test('nothing for a bye', () {
      expect(rounds(_side('a', all, all), _side('BYE', [], [])), isEmpty);
    });
  });
}
