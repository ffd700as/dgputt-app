import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/services/league/league_stats_totals_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// A StormPutt round of 6 putts per distance, 5 to 10 m.
Map<String, Object?> round(List<int> hits, {bool dnf = false}) => {
  'hits': hits.fold<int>(0, (a, b) => a + b),
  'putts': 36,
  'hitsPerDst': [0, ...hits, 0, 0],
  'puttsPerDst': [0, 6, 6, 6, 6, 6, 6, 0, 0],
  if (dnf) 'dnf': true,
};

LeagueEvent event(
  String id,
  EventFormat format, {
  Map<String, List<Object?>> rounds = const {},
  EventType type = EventType.classic,
  Map<String, Object?> extra = const {},
}) => LeagueEvent.fromJson({
  'id': id,
  'format': format.name,
  'type': type.name,
  ...extra,
  '_players': {
    for (final e in rounds.entries) e.key: {'uid': e.key, 'rounds': e.value},
  },
});

LeagueStatsTotals totalsOf(
  List<LeagueEvent> events, {
  Map<String, Object?> matches = const {},
}) => LeagueStatsTotalsService.of(events: events, matches: matches, uid: 'me');

void main() {
  test('StormPutt: my putts, and the league with me in it', () {
    final t = totalsOf([
      event(
        'e1',
        EventFormat.stormputt,
        rounds: {
          'me': [
            round([6, 6, 6, 3, 3, 3]),
          ],
          'you': [
            round([3, 3, 3, 0, 0, 0]),
          ],
        },
      ),
    ]);
    expect(t.events.length, 1);
    expect(t.player.putts, 36);
    expect(t.player.hitPercent, 75);
    expect(t.player.c1Core, 100);
    expect(t.player.c1Edge, 50);
    expect(t.league.putts, 72);
    expect(t.league.c1Core, 75);
    expect(t.league.c1Edge, 25);
  });

  test('two rounds in one event is one event', () {
    final r = round([6, 6, 6, 6, 6, 6]);
    final t = totalsOf([
      event(
        'e1',
        EventFormat.stormputt,
        rounds: {
          'me': [r, r],
        },
      ),
    ]);
    expect(t.events.length, 1);
    expect(t.player.putts, 72);
  });

  test('events without my putts, and DNF rounds, are not mine', () {
    final t = totalsOf([
      event(
        'e1',
        EventFormat.stormputt,
        rounds: {
          'me': [
            round([1, 1, 1, 1, 1, 1], dnf: true),
          ],
          'you': [
            round([6, 6, 6, 6, 6, 6]),
          ],
        },
      ),
    ]);
    expect(t.events.length, 0);
    expect(t.player.putts, 0);
    expect(t.player.hitPercent, isNull);
    expect(t.league.putts, 36);
  });

  test('Stations counts putts made, not points; no distance, no C1', () {
    final t = totalsOf([
      event(
        'e1',
        EventFormat.stations,
        rounds: {
          'me': [
            {
              'hits': 99,
              'putts': 10,
              'hitsPerSequence': [3, 4],
              'puttsPerSequence': [5, 5],
            },
          ],
        },
      ),
    ]);
    expect(t.player.hits, 7);
    expect(t.player.putts, 10);
    expect(t.player.hasDistances, isFalse);
    expect(t.player.c1Core, isNull);
  });

  test('Cornhole reads the matches, without byes and walkovers', () {
    Map<String, Object?> side(String uid, int score, List<int> seq) => {
      'uid': uid,
      'score': score,
      'sequences': seq,
    };
    final t = totalsOf(
      [event('e1', EventFormat.cornhole)],
      matches: {
        'e1': [
          {
            'a': {
              'player1': side('me', 11, [2, 1, 2]),
              'player2': side('you', 4, [0, 1, 1]),
            },
            'b': {
              'player1': side('me', 11, [2, 2]),
              'player2': {'uid': 'BYE'},
            },
          },
          null,
          {
            'c': {
              'player1': side('me', 0, [0, 0]),
              'player2': side('you', 0, [0, 0]),
            },
          },
        ],
      },
    );
    expect(t.events.length, 1);
    expect(t.player.hits, 5);
    expect(t.player.putts, 6);
    expect(t.league.putts, 12);
    expect(t.met, {'you': 1});
    expect(t.player.hasDistances, isFalse);
  });

  test('Cornhole doubles counts each member', () {
    Map<String, Object?> team(String uid, int score, List<String> uids) => {
      'uid': uid,
      'score': score,
      'sequences': [2, 2],
      'members': [
        for (final u in uids)
          {
            'uid': u,
            'sequences': [1, 1],
          },
      ],
    };
    final t = totalsOf(
      [event('e1', EventFormat.cornhole)],
      matches: {
        'e1': {
          '0': {
            'a': {
              'player1': team('t1', 11, ['me', 'x']),
              'player2': team('t2', 5, ['y', 'z']),
            },
          },
        },
      },
    );
    expect(t.player.hits, 2);
    expect(t.player.putts, 4);
    expect(t.league.putts, 16);
    expect(t.met, {'y': 1, 'z': 1});
  });

  test('a StormPutt bracket starts at 5 m', () {
    Map<String, Object?> side(String uid, List<int> hits) => {
      'uid': uid,
      'sequences': hits,
      'puttsPerSequence': [3, 3, 3, 3, 3, 3],
    };
    final t = totalsOf(
      [event('e1', EventFormat.stormputt, type: EventType.bracket)],
      matches: {
        'e1': [
          [
            {
              'player1': side('me', [3, 3, 3, 0, 0, 0]),
              'player2': side('you', [0, 0, 0, 3, 3, 3]),
            },
          ],
        ],
      },
    );
    expect(t.player.putts, 18);
    expect(t.player.c1Core, 100);
    expect(t.player.c1Edge, 0);
    expect(t.league.c1Core, 50);
  });

  group('hits per distance', () {
    Map<String, Object?> stations(
      List<Map<String, Object?>> stations, {
      String unit = 'meter',
    }) => {
      'formatConfig': {
        'id': 'f',
        'name': 'F',
        'distanceUnit': unit,
        'stations': stations,
      },
    };
    const stationRound = {
      'me': [
        {
          'hits': 99,
          'putts': 10,
          'hitsPerSequence': [3, 4],
          'puttsPerSequence': [5, 5],
        },
      ],
    };

    test('Cornhole counts at the distance of each round', () {
      Object match(List<int> mine) => {
        'a': {
          'player1': {'uid': 'me', 'score': 5, 'sequences': mine},
          'player2': {
            'uid': 'you',
            'score': 1,
            'sequences': [0, 0],
          },
        },
      };
      final t = totalsOf(
        [
          event(
            'e1',
            EventFormat.cornhole,
            extra: {
              'dstIndex': 2,
              'roundFormats': {
                '1': {'dstIndex': 5},
              },
            },
          ),
        ],
        matches: {
          'e1': [
            match([2, 1]),
            match([1, 0]),
          ],
        },
      );
      expect(t.player.hitsPerDst[2], 3);
      expect(t.player.puttsPerDst[2], 4);
      expect(t.player.hitsPerDst[5], 1);
      expect(t.player.puttsPerDst[5], 4);
      expect(t.player.rounds, 2);
      expect(t.byUid['you']!.puttsPerDst[5], 4);
    });

    test('Stations counts at the distance of each station', () {
      final t = totalsOf([
        event(
          'e1',
          EventFormat.stations,
          rounds: stationRound,
          extra: stations([
            {'key': 's1', 'putts': 5, 'distanceIndex': 0},
            {'key': 's2', 'putts': 5, 'distanceIndex': 11},
          ]),
        ),
      ]);
      expect(t.player.hitsPerDst[0], 3);
      expect(t.player.hitsPerDst[11], 4);
      expect(t.player.puttsPerDst.reduce((a, b) => a + b), 10);
    });

    test('typed distances go to the nearest one, far ones are left out', () {
      final t = totalsOf([
        event(
          'e1',
          EventFormat.stations,
          rounds: stationRound,
          extra: stations([
            {'key': 's1', 'putts': 5, 'customDistance': '20'},
            {'key': 's2', 'putts': 5, 'customDistance': '90'},
          ], unit: 'feet'),
        ),
      ]);
      expect(t.player.putts, 10);
      expect(t.player.puttsPerDst[2], 5);
      expect(t.player.puttsPerDst.reduce((a, b) => a + b), 5);
    });
  });
}
