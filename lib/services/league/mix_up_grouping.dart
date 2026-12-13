import 'dart:math';

/// Groups for a "Mix up" round: everyone gets groupmates they have shared a
/// group with as few times as possible across all earlier rounds.
///
/// [history] has one entry per unit (a player, or a team in doubles), listing
/// that unit's group in each earlier round, oldest first; 0 or null means it
/// had no group that round. Returns each unit's new group, 1-based, in the
/// same order as [history].
///
/// Group sizes match the other generating types: [totalGroups] groups whose
/// sizes differ by at most one, the larger ones first. Recent rounds weigh a
/// little more than old ones, so when a repeat cannot be avoided it falls on
/// a pair that met longer ago.
///
/// Method: several greedy draws, each placing units in a random order into
/// the open group where they have met the fewest current members, then
/// swapping pairs of units between groups while that lowers the repeats.
/// The draw with the fewest repeat meetings wins.
List<int> mixUpGroups(
  List<List<int?>> history,
  int totalGroups, {
  Random? random,
  int attempts = 30,
}) {
  final int n = history.length;
  if (n == 0) return const [];
  final Random rng = random ?? Random();
  final int groups = totalGroups.clamp(1, n);

  // meetings[a][b]: weighted count of earlier rounds where a and b shared a group.
  final List<List<double>> meetings = List.generate(
    n,
    (_) => List<double>.filled(n, 0),
  );
  final int rounds = history.fold(0, (m, h) => max(m, h.length));
  for (int q = 0; q < rounds; q++) {
    final double weight = 1 + (q + 1) / rounds;
    for (int a = 0; a < n; a++) {
      final int ga = _groupIn(history[a], q);
      if (ga <= 0) continue;
      for (int b = a + 1; b < n; b++) {
        if (_groupIn(history[b], q) != ga) continue;
        meetings[a][b] += weight;
        meetings[b][a] += weight;
      }
    }
  }

  final int base = n ~/ groups;
  final int larger = n % groups;
  final List<int> capacity = [
    for (int g = 0; g < groups; g++) base + (g < larger ? 1 : 0),
  ];

  List<int>? best;
  double bestCost = double.infinity;
  for (int attempt = 0; attempt < max(1, attempts); attempt++) {
    final List<int> order = List<int>.generate(n, (i) => i)..shuffle(rng);
    final List<List<int>> members = List.generate(groups, (_) => <int>[]);
    final List<int> assignment = List<int>.filled(n, 0);
    double cost = 0;

    for (final int unit in order) {
      double lowest = double.infinity;
      final List<int> candidates = [];
      for (int g = 0; g < groups; g++) {
        if (members[g].length >= capacity[g]) continue;
        double c = 0;
        for (final int other in members[g]) {
          c += meetings[unit][other];
        }
        if (c < lowest) {
          lowest = c;
          candidates
            ..clear()
            ..add(g);
        } else if (c == lowest) {
          candidates.add(g);
        }
      }
      final int pick = candidates[rng.nextInt(candidates.length)];
      members[pick].add(unit);
      assignment[unit] = pick + 1;
      cost += lowest;
    }

    cost = _improveBySwaps(assignment, meetings);

    if (cost < bestCost) {
      bestCost = cost;
      best = assignment;
      if (cost == 0) break;
    }
  }
  return best!;
}

/// Swaps units between groups while any swap lowers the total of repeat
/// meetings. Group sizes are unchanged. Returns the final total.
double _improveBySwaps(List<int> assignment, List<List<double>> meetings) {
  final int n = assignment.length;
  double costWith(int unit, int group, int skip) {
    double c = 0;
    for (int other = 0; other < n; other++) {
      if (other == unit || other == skip || assignment[other] != group) {
        continue;
      }
      c += meetings[unit][other];
    }
    return c;
  }

  bool improved = true;
  while (improved) {
    improved = false;
    for (int a = 0; a < n; a++) {
      for (int b = a + 1; b < n; b++) {
        final int ga = assignment[a];
        final int gb = assignment[b];
        if (ga == gb) continue;
        final double before = costWith(a, ga, b) + costWith(b, gb, a);
        final double after = costWith(a, gb, b) + costWith(b, ga, a);
        if (after < before - 1e-9) {
          assignment[a] = gb;
          assignment[b] = ga;
          improved = true;
        }
      }
    }
  }

  double total = 0;
  for (int a = 0; a < n; a++) {
    for (int b = a + 1; b < n; b++) {
      if (assignment[a] == assignment[b]) total += meetings[a][b];
    }
  }
  return total;
}

int _groupIn(List<int?> rounds, int q) =>
    q < rounds.length ? (rounds[q] ?? 0) : 0;
