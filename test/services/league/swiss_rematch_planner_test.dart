import 'package:dgputt/services/league/swiss_rematch_planner.dart';
import 'package:flutter_test/flutter_test.dart';

/// Round robin rounds for 4 players: after all three, every matchup is used.
const List<List<List<String>>> _fullRoundRobinOf4 = [
  [
    ['a', 'b'],
    ['c', 'd'],
  ],
  [
    ['a', 'c'],
    ['b', 'd'],
  ],
  [
    ['a', 'd'],
    ['b', 'c'],
  ],
];

Set<String> _keys(SwissRematchPlan plan) => {
  for (final p in plan.pairs) ([p.a, p.b]..sort()).join('|'),
};

void main() {
  test('never repeats the previous round when another way exists', () {
    final plan = planSwissRematchRound(
      active: ['a', 'b', 'c', 'd'],
      points: {'a': 6, 'b': 2, 'c': 2, 'd': 2},
      cumScore: const {},
      history: _fullRoundRobinOf4,
    );
    expect(plan.pairs, hasLength(2));
    expect(plan.byeUid, isNull);
    expect(_keys(plan).intersection({'a|d', 'b|c'}), isEmpty);
    expect(plan.rematchCount, 2);
  });

  test('picks the oldest rematch among equal records', () {
    final plan = planSwissRematchRound(
      active: ['a', 'b', 'c', 'd'],
      points: const {},
      cumScore: const {},
      history: _fullRoundRobinOf4,
    );
    // Round 0 (a|b, c|d) is older than round 1 (a|c, b|d).
    expect(_keys(plan), {'a|b', 'c|d'});
    expect(plan.pairs.every((p) => p.lastMetRound == 0), isTrue);
  });

  test('prefers a fresh matchup over any rematch', () {
    final plan = planSwissRematchRound(
      active: ['a', 'b', 'c', 'd'],
      points: {'a': 4, 'b': 4, 'c': 0, 'd': 0},
      cumScore: const {},
      history: [
        [
          ['a', 'b'],
          ['c', 'd'],
        ],
      ],
    );
    expect(plan.rematchCount, 0);
  });

  test('pairs by record when rematches are equal', () {
    final plan = planSwissRematchRound(
      active: ['a', 'b', 'c', 'd', 'e', 'f'],
      points: {'a': 8, 'b': 8, 'c': 4, 'd': 4, 'e': 0, 'f': 0},
      cumScore: const {},
      history: const [],
    );
    expect(_keys(plan), {'a|b', 'c|d', 'e|f'});
  });

  test('gives the bye to whoever has had the fewest', () {
    final plan = planSwissRematchRound(
      active: ['a', 'b', 'c'],
      points: {'a': 4, 'b': 2, 'c': 0},
      cumScore: const {},
      history: [
        [
          ['c', 'BYE'],
          ['a', 'b'],
        ],
        [
          ['b', 'BYE'],
          ['a', 'c'],
        ],
      ],
    );
    expect(plan.byeUid, 'a');
    expect(_keys(plan), {'b|c'});
  });

  test('is deterministic, so the preview is what gets written', () {
    SwissRematchPlan run() => planSwissRematchRound(
      active: ['d', 'b', 'a', 'c'],
      points: const {},
      cumScore: const {},
      history: _fullRoundRobinOf4,
    );
    expect(_keys(run()), _keys(run()));
  });
}
