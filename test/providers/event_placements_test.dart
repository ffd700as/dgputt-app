import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league/active_league/event_placements.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
  });

  LeagueEvent event(
    Map<String, Map<String, Object?>> players, {
    EventFormat format = EventFormat.stormputt,
    EventType type = EventType.classic,
    Map<String, Object?> extra = const {},
  }) => LeagueEvent.fromJson({
    'id': 'e',
    'format': format.name,
    'type': type.name,
    ...extra,
    '_players': {
      for (final e in players.entries) e.key: {'uid': e.key, ...e.value},
    },
  });

  Map<String, Object?> hits(List<int> rounds, {String? pair}) => {
    'rounds': [
      for (final int h in rounds) {'hits': h, 'putts': 36},
    ],
    'pairId': ?pair,
  };

  int? place(String uid, LeagueEvent e, [Object? matches]) =>
      EventPlacements.placeOf(uid, event: e, matches: matches);

  test('StormPutt adds up the rounds; equal scores share a place', () {
    final e = event({
      'a': hits([20, 20]),
      'b': hits([30, 10]),
      'c': hits([25, 25]),
      'd': hits([10, 10]),
    });
    expect([for (final u in 'abcd'.split('')) place(u, e)], [2, 2, 1, 4]);
    expect(place('stranger', e), isNull);
  });

  test('doubles gives both members the place of the team', () {
    final e = event(
      {
        'a': hits([10], pair: 'x'),
        'b': hits([20], pair: 'x'),
        'c': hits([16], pair: 'y'),
        'd': hits([5], pair: 'z'),
        'e': hits([6], pair: 'z'),
      },
      extra: {'playerMode': 'doubles'},
    );
    // c plays alone and counts double: 32.
    expect([for (final u in 'abcde'.split('')) place(u, e)], [2, 2, 1, 3, 3]);
  });

  test('a Time event goes to the lowest time, not the most hits', () {
    Map<String, Object?> timed(int made, int ms) => {
      'rounds': [
        {
          'hits': made,
          'putts': 5,
          'hitsPerSequence': [made],
          'puttsPerSequence': [5],
          'timeTotalMs': ms,
        },
      ],
    };
    final e = event(
      {'fast': timed(4, 20000), 'slow': timed(5, 90000)},
      format: EventFormat.stations,
      extra: {
        'formatConfig': {
          'id': 'f',
          'name': 'F',
          'roundEnd': 'time',
          'stations': [
            {'key': 's1', 'putts': 5, 'distanceIndex': 1},
          ],
        },
      },
    );
    expect(place('fast', e), 1);
    expect(place('slow', e), 2);
  });

  Map<String, Object?> side(String uid, int score) => {
    'uid': uid,
    'score': score,
    'sequences': [score > 5 ? 2 : 0],
    'puttsPerSequence': [2],
  };

  test('Cornhole goes by its matches', () {
    final e = event({'a': {}, 'b': {}}, format: EventFormat.cornhole);
    final matches = [
      {
        '1': {
          'id': '1',
          'finished': true,
          'winner': 'b',
          'player1': side('a', 3),
          'player2': side('b', 11),
        },
      },
    ];
    expect(place('b', e, matches), 1);
    expect(place('a', e, matches), 2);
  });

  test('a doubles bracket lists teams, and members take their place', () {
    final e = event(
      {
        'a': {'pairId': 'x'},
        'b': {'pairId': 'y'},
      },
      format: EventFormat.cornhole,
      type: EventType.bracket,
      extra: {'playerMode': 'doubles'},
    );
    final matches = [
      {
        '1': {
          'id': '1',
          'finished': true,
          'winner': 'x',
          'player1': side('x', 11),
          'player2': side('y', 3),
        },
      },
    ];
    expect(place('a', e, matches), 1);
    expect(place('b', e, matches), 2);
  });
}
