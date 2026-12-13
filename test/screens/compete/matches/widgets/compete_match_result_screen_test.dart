import 'package:dgputt/screens/compete/matches/widgets/compete_match_result_screen.dart';
import 'package:dgputt/services/compete/rating/player_rating_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CompeteMatchResultData.fromMatchMap', () {
    test('marks only the flagged winner when display names match', () {
      final CompeteMatchResultData result = CompeteMatchResultData.fromMatchMap(
        raw: <String, dynamic>{
          'type': 'jyly',
          'finished': true,
          'winnerName': 'Alex',
          'player1': <String, dynamic>{
            'uid': 'player_1',
            'displayName': 'Alex',
            'score': 20,
            'winner': true,
          },
          'player2': <String, dynamic>{
            'uid': 'player_2',
            'displayName': 'Alex',
            'score': 18,
            'winner': false,
          },
        },
      );

      expect(result.isDraw, isFalse);
      expect(result.player1.isWinner, isTrue);
      expect(result.player2.isWinner, isFalse);
    });
  });

  group('buildCompeteMatchPreviewResult', () {
    test(
      'marks only the higher-scoring player as winner when names match',
      () async {
        final CompeteMatchResultData result =
            await buildCompeteMatchPreviewResult(
              gameLabel: 'JYLY',
              player1Uid: 'player_1',
              player1Name: 'Alex',
              player1Score: 20,
              player2Uid: 'player_2',
              player2Name: 'Alex',
              player2Score: 18,
              isRated: false,
              outcomeForPlayer1: MatchOutcome.win,
              putts: 100,
              avgDistanceMeters: 6.0,
              previewRatingsLoader: () async => null,
            );

        expect(result.player1.isWinner, isTrue);
        expect(result.player2.isWinner, isFalse);
        expect(result.winnerName, 'Alex');
      },
    );

    test(
      'ignores preview rating load failures and still returns a preview',
      () async {
        final CompeteMatchResultData result =
            await buildCompeteMatchPreviewResult(
              gameLabel: 'Cornhole',
              player1Uid: 'player_1',
              player1Name: 'Player One',
              player1Score: 21,
              player2Uid: 'player_2',
              player2Name: 'Player Two',
              player2Score: 18,
              isRated: true,
              outcomeForPlayer1: MatchOutcome.win,
              putts: 10,
              avgDistanceMeters: 8.2,
              previewRatingsLoader: () async {
                throw StateError('ratings unavailable');
              },
            );

        expect(result.isFinalized, isFalse);
        expect(result.player1.isWinner, isTrue);
        expect(result.player2.isWinner, isFalse);
        expect(result.player1.ratingChange, isNull);
        expect(result.player2.ratingChange, isNull);
      },
    );
  });
}
