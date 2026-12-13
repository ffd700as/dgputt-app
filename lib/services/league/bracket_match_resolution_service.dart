import 'package:dgputt/models/cornhole_models.dart';

class BracketMatchResolutionService {
  ({CornholeMatch? match, int overlap}) selectTargetMatch({
    required List<CornholeMatch> roundMatches,
    required Set<String> targetUids,
    required bool Function(Map<String, dynamic> side, String uid) sideHasUid,
    String forcedMatchId = '',
  }) {
    final String forced = forcedMatchId.trim();
    if (forced.isNotEmpty) {
      for (final CornholeMatch match in roundMatches) {
        if ((match.id?.toString().trim() ?? '') == forced) {
          return (match: match, overlap: targetUids.length);
        }
      }
      return (match: null, overlap: 0);
    }

    CornholeMatch? best;
    int bestScore = -1;
    for (final CornholeMatch match in roundMatches) {
      final Map<String, dynamic> p1 = Map<String, dynamic>.from(match.player1);
      final Map<String, dynamic> p2 = Map<String, dynamic>.from(match.player2);
      int score = 0;
      for (final String uid in targetUids) {
        if (sideHasUid(p1, uid) || sideHasUid(p2, uid)) {
          score++;
        }
      }
      if (score > bestScore) {
        bestScore = score;
        best = match;
      }
    }
    return (match: best, overlap: bestScore);
  }

  String resolveWinnerId({
    required String uid1,
    required String uid2,
    required int score1,
    required int score2,
    required bool player1MarkedWinner,
    required bool player2MarkedWinner,
  }) {
    final bool tiedScore = uid1 != 'BYE' && uid2 != 'BYE' && score1 == score2;
    if (uid1 == 'BYE' && uid2.isNotEmpty && uid2 != 'BYE') return uid2;
    if (uid2 == 'BYE' && uid1.isNotEmpty && uid1 != 'BYE') return uid1;
    if (tiedScore) return '';
    if (score1 > score2) return uid1;
    if (score2 > score1) return uid2;

    final String existingWinner = player1MarkedWinner
        ? uid1
        : (player2MarkedWinner ? uid2 : '');
    return existingWinner.isNotEmpty ? existingWinner : uid1;
  }

  String statusForWinner({
    required String winnerId,
    required String uid1,
    required String uid2,
  }) {
    if (winnerId.isEmpty) return 'pending';
    return (uid1 == 'BYE' || uid2 == 'BYE') ? 'bye' : 'done';
  }
}
