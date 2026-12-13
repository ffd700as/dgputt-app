import 'package:dgputt/services/league/event_score_guard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('eventPlayersHaveEnteredScores', () {
    test('ignores empty round templates in list form', () {
      expect(
        eventPlayersHaveEnteredScores({
          'player': {
            'rounds': [
              {
                'putts': 0,
                'puttsPerSequence': [0, 0, 0],
                'tieBreakPuttsPerSequence': <int>[],
              },
            ],
          },
        }),
        isFalse,
      );
    });

    test('finds an all-misses score from the putt total', () {
      expect(
        eventPlayersHaveEnteredScores({
          'player': {
            'rounds': [
              {'hits': 0, 'putts': 3},
            ],
          },
        }),
        isTrue,
      );
    });

    test('finds scores in sparse Realtime Database maps', () {
      expect(
        eventPlayersHaveEnteredScores({
          'player': {
            'rounds': {
              '2': {
                'puttsPerSequence': {'4': 2},
              },
            },
          },
        }),
        isTrue,
      );
    });

    test('finds tie-break putts when the regulation total is zero', () {
      expect(
        eventPlayersHaveEnteredScores({
          'player': {
            'rounds': {
              '0': {
                'putts': 0,
                'tieBreakPuttsPerSequence': [2],
              },
            },
          },
        }),
        isTrue,
      );
    });
  });
}
