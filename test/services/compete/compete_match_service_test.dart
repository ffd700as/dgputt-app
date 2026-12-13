import 'package:dgputt/services/compete/compete_match_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CompeteMatchService', () {
    test('index updates include per-player distance indexes', () {
      final updates = CompeteMatchService.buildUpsertMatchesDataUpdates(
        matchId: 'match-1',
        challengeId: 'challenge-1',
        type: 'sevens',
        status: 'active',
        challengerUid: 'player-a',
        challengerName: 'Player A',
        opponentUid: 'player-b',
        opponentName: 'Player B',
        distanceIndex: 6,
        player1DistanceIndex: 6,
        player2DistanceIndex: 9,
        handicap: true,
      );

      final challengerEntry =
          updates['_competeMatches/matchesData/player-a/player-b/match-1']
              as Map<String, dynamic>;
      final opponentEntry =
          updates['_competeMatches/matchesData/player-b/player-a/match-1']
              as Map<String, dynamic>;

      expect(challengerEntry['player1DistanceIndex'], 6);
      expect(challengerEntry['player2DistanceIndex'], 9);
      expect(opponentEntry['player1DistanceIndex'], 6);
      expect(opponentEntry['player2DistanceIndex'], 9);
      expect(challengerEntry['handicap'], true);
      expect(opponentEntry['handicap'], true);
    });

    test('index updates fall back to shared distance for standard matches', () {
      final updates = CompeteMatchService.buildUpsertMatchesDataUpdates(
        matchId: 'match-2',
        challengeId: 'challenge-2',
        type: 'cornhole',
        status: 'active',
        challengerUid: 'player-a',
        challengerName: 'Player A',
        opponentUid: 'player-b',
        opponentName: 'Player B',
        distanceIndex: 5,
      );

      final challengerEntry =
          updates['_competeMatches/matchesData/player-a/player-b/match-2']
              as Map<String, dynamic>;

      expect(challengerEntry['player1DistanceIndex'], 5);
      expect(challengerEntry['player2DistanceIndex'], 5);
    });
  });
}
