import 'package:dgputt/models/cornhole_models.dart';

/// How many rounds a cornhole event needs, and what the standings say about
/// stopping. Pure, so the TD page and tests share one set of numbers.
class CornholeRoundGuidance {
  const CornholeRoundGuidance._();

  /// Rounds for everyone to play everyone once; odd counts add a bye round.
  static int roundRobinRounds(int n) => (n <= 1) ? 0 : (n.isEven ? n - 1 : n);

  /// Rounds until at most one entrant is unbeaten: log2 of n, rounded up.
  static int swissMin(int n) => (n <= 1) ? 1 : (n - 1).toRadixString(2).length;

  /// Past this, Swiss is a Round Robin with worse ordering.
  static int swissMax(int n) {
    final int rr = roundRobinRounds(n);
    final int upper = rr >= 1 ? rr : 1;
    final int candidate = swissMin(n) + 3;
    return candidate < upper ? candidate : upper;
  }

  /// One round past the minimum settles the places behind the winner, but
  /// never past the maximum: with 2 players that would recommend a rematch.
  static int swissRecommended(int n) {
    final int rec = swissMin(n) + 1;
    final int max = swissMax(n);
    return rec < max ? rec : max;
  }

  /// Round Robin while it is short; Swiss once it saves real rounds.
  static bool recommendsRoundRobin(int n) => n <= 4;
}

/// An entrant's record from finished matches; a bye counts as a win.
class CornholeRecord {
  final String uid;
  final String name;
  final int wins;
  final int losses;

  const CornholeRecord({
    required this.uid,
    required this.name,
    required this.wins,
    required this.losses,
  });
}

/// Records after the rounds up to and including [throughRound] (0-based),
/// best first.
List<CornholeRecord> cornholeRecords(
  Map<int, List<CornholeMatch>> matchesPerRound,
  int throughRound,
) {
  final Map<String, int> wins = {};
  final Map<String, int> losses = {};
  final Map<String, String> names = {};

  for (int r = 0; r <= throughRound; r++) {
    for (final m in matchesPerRound[r] ?? const <CornholeMatch>[]) {
      if (m.finished != true) continue;
      final sides = [m.player1, m.player2];
      for (final side in sides) {
        final String? uid = side['uid'] as String?;
        if (uid == null || uid == 'BYE') continue;
        names[uid] = (side['displayName'] as String?) ?? uid;
        if (side['winner'] == true) {
          wins[uid] = (wins[uid] ?? 0) + 1;
        } else {
          losses[uid] = (losses[uid] ?? 0) + 1;
        }
      }
    }
  }

  final records = [
    for (final uid in names.keys)
      CornholeRecord(
        uid: uid,
        name: names[uid]!,
        wins: wins[uid] ?? 0,
        losses: losses[uid] ?? 0,
      ),
  ];
  records.sort((a, b) {
    if (a.wins != b.wins) return b.wins.compareTo(a.wins);
    return a.losses.compareTo(b.losses);
  });
  return records;
}
