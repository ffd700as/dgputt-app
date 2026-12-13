/// Pairs a Swiss round once every fresh matchup is used up.
///
/// Strict Swiss never repeats a matchup, so with enough rounds it runs out of
/// pairings. This planner lets the TD keep playing: it still pairs players by
/// record, and when a matchup has to repeat it picks the one that happened the
/// fewest times and longest ago. It never repeats the previous round's matchup
/// when there is any other way.
///
/// Pure and deterministic, so the TD's preview is the round that gets written.
library;

/// One match in a planned round. [timesMet] and [lastMetRound] (0-based,
/// null when they never met) let the UI say which matches are rematches.
class SwissRematchPair {
  final String a;
  final String b;
  final int timesMet;
  final int? lastMetRound;

  const SwissRematchPair({
    required this.a,
    required this.b,
    required this.timesMet,
    this.lastMetRound,
  });

  bool get isRematch => timesMet > 0;
}

class SwissRematchPlan {
  final List<SwissRematchPair> pairs;

  /// The player sitting out, or null with an even roster.
  final String? byeUid;

  const SwissRematchPlan({required this.pairs, this.byeUid});

  int get rematchCount => pairs.where((p) => p.isRematch).length;
}

const String _bye = 'BYE';

/// Plans the round after [history].
///
/// [history] holds each earlier round's matches as `[uidA, uidB]` pairs, in
/// round order; a bye is a pair whose second uid is `'BYE'`. [points] and
/// [cumScore] are the standings going into this round.
SwissRematchPlan planSwissRematchRound({
  required List<String> active,
  required Map<String, int> points,
  required Map<String, int> cumScore,
  required List<List<List<String>>> history,
}) {
  final Map<String, int> timesMet = {};
  final Map<String, int> lastMet = {};
  final Map<String, int> byes = {};

  String key(String a, String b) => a.compareTo(b) < 0 ? '$a|$b' : '$b|$a';

  for (int r = 0; r < history.length; r++) {
    for (final pair in history[r]) {
      if (pair.length < 2) continue;
      final String a = pair[0];
      final String b = pair[1];
      if (b == _bye) {
        byes[a] = (byes[a] ?? 0) + 1;
        continue;
      }
      if (a == _bye) {
        byes[b] = (byes[b] ?? 0) + 1;
        continue;
      }
      final k = key(a, b);
      timesMet[k] = (timesMet[k] ?? 0) + 1;
      lastMet[k] = r;
    }
  }

  int byStanding(String a, String b) {
    final int pa = points[a] ?? 0, pb = points[b] ?? 0;
    if (pa != pb) return pb.compareTo(pa);
    final int ca = cumScore[a] ?? 0, cb = cumScore[b] ?? 0;
    if (ca != cb) return cb.compareTo(ca);
    return a.compareTo(b); // stable, so the preview matches what is written
  }

  final List<String> roster = List<String>.from(active)..sort(byStanding);

  // The bye goes to whoever has had the fewest, then to the lowest standing.
  String? byeUid;
  if (roster.length.isOdd) {
    String? best;
    for (final u in roster.reversed) {
      if (best == null || (byes[u] ?? 0) < (byes[best] ?? 0)) best = u;
    }
    byeUid = best;
    roster.remove(byeUid);
  }

  final int lastRound = history.length - 1;

  // Lower is better. The weights rank the rules: fewest meetings first, then
  // no repeat of last round, then close records, then the oldest rematch.
  int cost(String a, String b) {
    final k = key(a, b);
    final int met = timesMet[k] ?? 0;
    int c = met * 1000000;
    final int? last = lastMet[k];
    if (last != null && last == lastRound) c += 100000;
    c += ((points[a] ?? 0) - (points[b] ?? 0)).abs() * 100;
    if (last != null) c += last + 1;
    return c;
  }

  // Start from the standings order, then swap partners between two matches
  // while that lowers the total cost.
  final List<List<String>> pairs = [
    for (int i = 0; i + 1 < roster.length; i += 2) [roster[i], roster[i + 1]],
  ];

  bool improved = true;
  int passes = 0;
  while (improved && passes++ < 100) {
    improved = false;
    for (int i = 0; i < pairs.length; i++) {
      for (int j = i + 1; j < pairs.length; j++) {
        final String a = pairs[i][0], b = pairs[i][1];
        final String c = pairs[j][0], d = pairs[j][1];
        final int now = cost(a, b) + cost(c, d);
        final int swapAC = cost(a, c) + cost(b, d);
        final int swapAD = cost(a, d) + cost(b, c);
        if (swapAC < now && swapAC <= swapAD) {
          pairs[i] = [a, c];
          pairs[j] = [b, d];
          improved = true;
        } else if (swapAD < now) {
          pairs[i] = [a, d];
          pairs[j] = [b, c];
          improved = true;
        }
      }
    }
  }

  // Keep the top of the standings at the top of the match list.
  for (final p in pairs) {
    p.sort(byStanding);
  }
  pairs.sort((x, y) => byStanding(x[0], y[0]));

  return SwissRematchPlan(
    byeUid: byeUid,
    pairs: [
      for (final p in pairs)
        SwissRematchPair(
          a: p[0],
          b: p[1],
          timesMet: timesMet[key(p[0], p[1])] ?? 0,
          lastMetRound: lastMet[key(p[0], p[1])],
        ),
    ],
  );
}

/// A planned rematch round in display names, for the TD's preview.
class SwissRematchPreview {
  final List<SwissRematchPreviewMatch> matches;
  final String? byeName;

  const SwissRematchPreview({required this.matches, this.byeName});
}

class SwissRematchPreviewMatch {
  final String nameA;
  final String nameB;

  /// 0-based round the two last met, or null for a fresh matchup.
  final int? lastMetRound;

  const SwissRematchPreviewMatch({
    required this.nameA,
    required this.nameB,
    this.lastMetRound,
  });
}
