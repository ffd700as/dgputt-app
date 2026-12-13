import 'package:dgputt/services/league/player_copy_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// One finished cornhole match, written the way the app writes them.
Map<String, dynamic> cornholeMatch({
  required String a,
  required String b,
  required int scoreA,
  required int scoreB,
  List<int> seqA = const <int>[],
  List<int> seqB = const <int>[],
}) {
  return <String, dynamic>{
    'id': '$a-$b',
    'finished': true,
    'player1': <String, dynamic>{
      'uid': a,
      'score': scoreA,
      'winner': scoreA > scoreB,
      'sequences': seqA,
    },
    'player2': <String, dynamic>{
      'uid': b,
      'score': scoreB,
      'winner': scoreB > scoreA,
      'sequences': seqB,
    },
  };
}

Map<dynamic, dynamic> playersOf(Iterable<String> uids) {
  return <dynamic, dynamic>{
    for (final String uid in uids)
      uid: <String, dynamic>{'uid': uid, 'displayName': uid},
  };
}

void main() {
  group('where a copy source says players finished', () {
    test('cornhole is ranked by its own standings, not by totalScore', () {
      // Every cornhole player carries totalScore: null, which is what made the
      // old ranking a no-op and "copy the top 4" arbitrary.
      final Map<dynamic, dynamic> players = playersOf(<String>['a', 'b', 'c']);

      final Map<String, int> places = PlayerCopyService.placementsFor(
        eventData: <String, dynamic>{
          'type': 'classic',
          'format': 'cornhole',
          'playerMode': 'singles',
          'matches': <String, dynamic>{
            '0': <String, dynamic>{
              'm1': cornholeMatch(a: 'a', b: 'b', scoreA: 11, scoreB: 4),
            },
            '1': <String, dynamic>{
              'm2': cornholeMatch(a: 'a', b: 'c', scoreA: 11, scoreB: 6),
              'm3': cornholeMatch(a: 'b', b: 'c', scoreA: 11, scoreB: 9),
            },
          },
        },
        playersRaw: players,
      );

      // a won twice, b once, c never.
      expect(places['a'], 1);
      expect(places['b'], 2);
      expect(places['c'], 3);
    });

    test('a null totalScore no longer decides anything', () {
      final Map<dynamic, dynamic> players = <dynamic, dynamic>{
        'winner': <String, dynamic>{'uid': 'winner', 'totalScore': null},
        'loser': <String, dynamic>{'uid': 'loser', 'totalScore': null},
      };

      final Map<String, int> places = PlayerCopyService.placementsFor(
        eventData: <String, dynamic>{
          'type': 'classic',
          'format': 'cornhole',
          'playerMode': 'singles',
          'matches': <String, dynamic>{
            '0': <String, dynamic>{
              'm1': cornholeMatch(
                a: 'winner',
                b: 'loser',
                scoreA: 11,
                scoreB: 2,
              ),
            },
          },
        },
        playersRaw: players,
      );

      expect(places['winner'], 1);
      expect(places['loser'], 2);
    });

    test('fixed-team doubles gives both members their team place', () {
      final Map<dynamic, dynamic> players = <dynamic, dynamic>{
        'a1': <String, dynamic>{'uid': 'a1', 'pairId': 'teamA'},
        'a2': <String, dynamic>{'uid': 'a2', 'pairId': 'teamA'},
        'b1': <String, dynamic>{'uid': 'b1', 'pairId': 'teamB'},
        'b2': <String, dynamic>{'uid': 'b2', 'pairId': 'teamB'},
      };

      final Map<String, int> places = PlayerCopyService.placementsFor(
        eventData: <String, dynamic>{
          'type': 'classic',
          'format': 'cornhole',
          'playerMode': 'doubles',
          'doublesPairingMode': 'manual',
          'matches': <String, dynamic>{
            '0': <String, dynamic>{
              'm1': cornholeMatch(
                a: 'teamA',
                b: 'teamB',
                scoreA: 11,
                scoreB: 5,
              ),
            },
          },
        },
        playersRaw: players,
      );

      expect(places['a1'], 1);
      expect(places['a2'], 1);
      expect(places['b1'], 2);
      expect(places['b2'], 2);
    });

    test('a field event is ranked on total hits across its rounds', () {
      final Map<dynamic, dynamic> players = <dynamic, dynamic>{
        'low': <String, dynamic>{
          'uid': 'low',
          'rounds': <dynamic>[
            <String, dynamic>{'hits': 3},
            <String, dynamic>{'hits': 4},
          ],
        },
        'high': <String, dynamic>{
          'uid': 'high',
          'rounds': <dynamic>[
            <String, dynamic>{'hits': 9},
            <String, dynamic>{'hits': 8},
          ],
        },
      };

      final Map<String, int> places = PlayerCopyService.placementsFor(
        eventData: <String, dynamic>{
          'type': 'classic',
          'format': 'stormputt',
          'playerMode': 'singles',
        },
        playersRaw: players,
      );

      expect(places['high'], 1);
      expect(places['low'], 2);
    });

    test('a cornhole event with no matches yet places nobody above anyone', () {
      final Map<String, int> places = PlayerCopyService.placementsFor(
        eventData: <String, dynamic>{
          'type': 'classic',
          'format': 'cornhole',
          'playerMode': 'singles',
        },
        playersRaw: playersOf(<String>['a', 'b']),
      );

      // Falls through to total hits, which are zero for everyone, so the two
      // share first rather than one being picked arbitrarily as the top seed.
      expect(places['a'], 1);
      expect(places['b'], 1);
    });
  });
}
