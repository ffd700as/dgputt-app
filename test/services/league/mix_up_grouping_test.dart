import 'dart:math';

import 'package:dgputt/services/league/mix_up_grouping.dart';
import 'package:flutter_test/flutter_test.dart';

/// Plays [rounds] rounds: a random round 1, then mix up every round after.
/// Returns each round's groups, as rounds[r][unit] = group.
List<List<int>> _playRounds(int units, int groups, int rounds, Random rng) {
  final List<int> order = List<int>.generate(units, (i) => i)..shuffle(rng);
  final List<int> first = List<int>.filled(units, 0);
  for (int i = 0; i < units; i++) {
    first[order[i]] = i % groups + 1;
  }
  final List<List<int>> played = [first];
  for (int r = 1; r < rounds; r++) {
    played.add(
      mixUpGroups(
        [
          for (int u = 0; u < units; u++) [for (final g in played) g[u]],
        ],
        groups,
        random: rng,
      ),
    );
  }
  return played;
}

/// Pairs in round [r] who already shared a group in an earlier round.
int _repeatPairs(List<List<int>> played, int r) {
  int repeats = 0;
  final int units = played[r].length;
  for (int a = 0; a < units; a++) {
    for (int b = a + 1; b < units; b++) {
      if (played[r][a] != played[r][b]) continue;
      if ([
        for (int q = 0; q < r; q++) played[q][a] == played[q][b],
      ].any((x) => x)) {
        repeats++;
      }
    }
  }
  return repeats;
}

Map<int, int> _sizes(List<int> groups) {
  final Map<int, int> sizes = {};
  for (final g in groups) {
    sizes[g] = (sizes[g] ?? 0) + 1;
  }
  return sizes;
}

void main() {
  test('16 players in 4 groups: no repeats in rounds 2 and 3, few in 4', () {
    for (int seed = 0; seed < 20; seed++) {
      final played = _playRounds(16, 4, 4, Random(seed));
      expect(_repeatPairs(played, 1), 0, reason: 'seed $seed round 2');
      expect(_repeatPairs(played, 2), 0, reason: 'seed $seed round 3');
      // The old one-round-memory version rebuilt round 2 here: 24 pairs.
      expect(
        _repeatPairs(played, 3),
        lessThanOrEqualTo(4),
        reason: 'seed $seed',
      );
    }
  });

  test('12 players in 3 groups hit the minimum of 3 repeats in round 2', () {
    // Four players from three old groups always include one old pair, so
    // each of the three new groups holds at least one.
    for (int seed = 0; seed < 20; seed++) {
      final played = _playRounds(12, 3, 2, Random(seed));
      expect(_repeatPairs(played, 1), 3, reason: 'seed $seed');
    }
  });

  test('never copies an earlier round outright', () {
    for (int seed = 0; seed < 20; seed++) {
      final played = _playRounds(12, 3, 5, Random(seed));
      for (int r = 1; r < played.length; r++) {
        // A copy of an earlier round would repeat every pair: 3 groups of 4
        // hold 18 pairs.
        expect(_repeatPairs(played, r), lessThan(18), reason: 'seed $seed');
      }
    }
  });

  test('keeps group sizes within one of each other', () {
    final played = _playRounds(18, 4, 3, Random(1));
    for (final round in played.skip(1)) {
      final sizes = _sizes(round);
      expect(sizes.length, 4);
      expect(sizes.values.reduce(max) - sizes.values.reduce(min), lessThan(2));
    }
  });

  test('players without earlier groups are still placed', () {
    final groups = mixUpGroups(
      [
        [1],
        [1],
        [2],
        [2],
        [null],
        [0],
      ],
      2,
      random: Random(3),
    );
    expect(groups.length, 6);
    expect(groups.every((g) => g == 1 || g == 2), isTrue);
    // The two pairs from the earlier round are split.
    expect(groups[0], isNot(groups[1]));
    expect(groups[2], isNot(groups[3]));
  });

  test('handles an empty roster and more groups than players', () {
    expect(mixUpGroups([], 3), isEmpty);
    expect(
      mixUpGroups(
        [
          [1],
          [1],
        ],
        5,
        random: Random(0),
      ).toSet().length,
      2,
    );
  });
}
