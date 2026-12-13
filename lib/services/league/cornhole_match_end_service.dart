/// How a cornhole match ended.
enum CornholeMatchEnd { player1, player2, draw }

/// When a cornhole match is over, and how.
///
/// The caller decides whether the score can be judged at all (no half-entered
/// set, every teammate has thrown the same number of sets). This decides what
/// the score then means.
class CornholeMatchEndService {
  const CornholeMatchEndService._();

  /// The result of a match standing at [player1Score] - [player2Score], or
  /// null while it goes on.
  ///
  /// With [drawsAllowed] a match ends level when both sides stand equal at or
  /// past [pointsToWin], or equal once [maxSets] have been played.
  static CornholeMatchEnd? resolve({
    required int player1Score,
    required int player2Score,
    required int pointsToWin,
    bool winByTwo = false,
    bool suddenDeath = false,
    bool drawsAllowed = false,
    int? maxSets,
    int completedSets = 0,
  }) {
    CornholeMatchEnd leader() => player1Score > player2Score
        ? CornholeMatchEnd.player1
        : CornholeMatchEnd.player2;

    final bool level = player1Score == player2Score;
    final int difference = (player1Score - player2Score).abs();
    final int requiredDiff = winByTwo ? 2 : 1;

    if (suddenDeath && !level) return leader();

    final bool reachedTarget =
        player1Score >= pointsToWin || player2Score >= pointsToWin;
    if (reachedTarget) {
      if (drawsAllowed && level) return CornholeMatchEnd.draw;
      if (difference >= requiredDiff) return leader();
    }

    if (maxSets != null && completedSets >= maxSets) {
      if (difference >= requiredDiff) return leader();
      if (drawsAllowed && level) return CornholeMatchEnd.draw;
    }

    return null;
  }
}
