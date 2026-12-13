import 'package:dgputt/models/cornhole_models.dart';

class BracketStateService {
  bool currentUserMatchFinished({
    required List<CornholeMatch> roundMatches,
    required String uid,
    String? pairId,
  }) {
    for (final CornholeMatch match in roundMatches) {
      if (_sideHasCurrentUser(match.player1, uid, pairId) ||
          _sideHasCurrentUser(match.player2, uid, pairId)) {
        return match.finished == true;
      }
    }
    return false;
  }

  bool currentUserEliminated({
    required Map<int, List<CornholeMatch>> matchesPerRound,
    required int currentRound,
    required bool eventFinished,
    required bool eventOngoing,
    required String uid,
    String? pairId,
  }) {
    if (eventFinished || !eventOngoing) return false;
    if (currentRound <= 0) return false;
    final int currentRoundIndex = currentRound - 1;

    final List<CornholeMatch> currentMatches =
        matchesPerRound[currentRoundIndex] ?? const <CornholeMatch>[];
    for (final CornholeMatch match in currentMatches) {
      if (_sideHasCurrentUser(match.player1, uid, pairId) ||
          _sideHasCurrentUser(match.player2, uid, pairId)) {
        return false;
      }
    }

    bool hadFinishedLoss = false;
    for (int r = 0; r < currentRoundIndex; r++) {
      final List<CornholeMatch> roundMatches =
          matchesPerRound[r] ?? const <CornholeMatch>[];
      for (final CornholeMatch match in roundMatches) {
        final String mySideUid = _sideUidForCurrentUser(match, uid, pairId);
        if (mySideUid.isEmpty) continue;
        if (match.finished != true) continue;
        final String winnerUid = _winnerUidOf(match);
        if (winnerUid.isEmpty) continue;
        if (winnerUid != mySideUid) {
          hadFinishedLoss = true;
        }
      }
    }
    return hadFinishedLoss;
  }

  bool _sideHasCurrentUser(
    Map<String, dynamic> side,
    String uid,
    String? pairId,
  ) {
    final String sideUid = side['uid']?.toString() ?? '';
    if (sideUid == uid || (pairId != null && sideUid == pairId)) {
      return true;
    }
    final dynamic members = side['members'];
    if (members is List) {
      for (final dynamic m in members) {
        if (m is Map && m['uid']?.toString() == uid) return true;
      }
    }
    return false;
  }

  String _sideUidForCurrentUser(
    CornholeMatch match,
    String uid,
    String? pairId,
  ) {
    if (_sideHasCurrentUser(match.player1, uid, pairId)) {
      return match.player1['uid']?.toString() ?? '';
    }
    if (_sideHasCurrentUser(match.player2, uid, pairId)) {
      return match.player2['uid']?.toString() ?? '';
    }
    return '';
  }

  String _winnerUidOf(CornholeMatch match) {
    final String uid1 = match.player1['uid']?.toString() ?? '';
    final String uid2 = match.player2['uid']?.toString() ?? '';
    if (match.player1['winner'] == true && uid1.isNotEmpty) return uid1;
    if (match.player2['winner'] == true && uid2.isNotEmpty) return uid2;
    final int score1 = int.tryParse('${match.player1['score'] ?? 0}') ?? 0;
    final int score2 = int.tryParse('${match.player2['score'] ?? 0}') ?? 0;
    if (uid1 == 'BYE' && uid2.isNotEmpty && uid2 != 'BYE') return uid2;
    if (uid2 == 'BYE' && uid1.isNotEmpty && uid1 != 'BYE') return uid1;
    if (score1 > score2) return uid1;
    if (score2 > score1) return uid2;
    return '';
  }
}
