import 'package:dgputt/services/league/bracket_winner_propagation_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_event_database.dart';

void main() {
  late FakeEventDatabase db;

  setUp(() {
    db = FakeEventDatabase()
      ..write('matches', <String, dynamic>{
        '0': <String, dynamic>{
          'a': <String, dynamic>{
            'id': 'a',
            'nextMatchId': 'b',
            'nextSlot': 'A',
          },
        },
        '1': <String, dynamic>{
          'b': <String, dynamic>{
            'id': 'b',
            'starterUid': 'Cy',
            'player2': <String, dynamic>{'uid': 'Cy', 'score': 0},
          },
        },
      });
  });

  Future<void> finish(String winner) =>
      BracketWinnerPropagationService(eventRef: db.ref)
          .propagateWinnerToNextMatch(
            roundIndex: 0,
            currentMatchKey: 'a',
            currentMatchId: 'a',
            currentShortId: null,
            winnerUid: winner,
            winnerName: winner,
            winnerMembers: const <Map<String, dynamic>>[],
          );

  test('Finish pressed after the next match began wipes nothing', () async {
    await finish('Ada');
    db
      ..write('matches/1/b/player1/sequences', <int>[2, 2])
      ..write('matches/1/b/player1/score', 6)
      ..write('matches/1/b/player2/sequences', <int>[1, 1])
      ..write('matches/1/b/player2/score', 2);
    final Object? before = db.read('matches/1/b');

    await finish('Ada');

    expect(db.read('matches/1/b'), before);
  });

  test('a new winner still takes over the place', () async {
    await finish('Ada');
    await finish('Bo');
    expect(db.read('matches/1/b/player1/uid'), 'Bo');
  });
}
