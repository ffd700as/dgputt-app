import 'package:dgputt/services/putting_lab/putter_battle.dart';
import 'package:flutter_test/flutter_test.dart';

PutterBattle _battle({
  List<String> putters = const ['a', 'b', 'c'],
  int rounds = 20,
  double rate = 0.7,
}) => PutterBattle(
  putterIds: putters,
  distanceIndex: 4,
  plannedRounds: rounds,
  expectedRate: rate,
);

/// Saves a round where only [hits] went in, whatever is being tapped.
void _play(PutterBattle battle, Set<String> hits) {
  for (final String id in battle.hits.keys) {
    if (battle.missed(id) == hits.contains(id)) battle.toggle(id);
  }
  battle.saveRound();
}

List<(String, int, int)> _table(PutterBattle b) => [
  for (final s in b.standings) (s.putterId, s.hits, s.place),
];

void main() {
  test('adds up hits and ranks by total', () {
    final battle = _battle();
    _play(battle, {'b', 'c'});
    _play(battle, {'c'});
    expect(_table(battle), [('c', 2, 1), ('b', 1, 2), ('a', 0, 3)]);
    expect(battle.rounds, 2);
  });

  test('equal totals share a place and keep their order', () {
    final battle = _battle();
    _play(battle, {'c'});
    _play(battle, {'a', 'b'});
    expect(_table(battle), [('c', 1, 1), ('a', 1, 1), ('b', 1, 1)]);
    _play(battle, {'a', 'b'});
    expect(_table(battle), [('a', 2, 1), ('b', 2, 1), ('c', 1, 3)]);
  });

  test('a tie for first is a shared title', () {
    final battle = _battle();
    _play(battle, {'a', 'b'});
    expect(battle.champions, ['a', 'b']);
  });

  test('is over after the planned rounds, and then nothing changes', () {
    final battle = _battle(rounds: 2);
    _play(battle, {'a'});
    expect(battle.isOver, isFalse);
    _play(battle, {'a'});
    expect(battle.isOver, isTrue);
    battle
      ..toggle('b')
      ..chooseTap(BattleTap.hits)
      ..saveRound();
    expect(battle.rounds, 2);
    expect(battle.hits, {'a': 2, 'b': 0, 'c': 0});
    expect(battle.missedCount, 0);
  });

  group('undo', () {
    test('brings back the round as it was tapped', () {
      final battle = _battle();
      _play(battle, {'a', 'c'});
      battle.undoRound();
      expect(battle.rounds, 0);
      expect(battle.hits, {'a': 0, 'b': 0, 'c': 0});
      expect(battle.missed('b'), isTrue);
      expect(battle.missedCount, 1);
      expect(battle.canUndo, isFalse);
    });

    test('works after the last round, and does nothing before the first', () {
      final battle = _battle(rounds: 1)..undoRound();
      _play(battle, {'c'});
      battle.undoRound();
      expect(battle.isOver, isFalse);
      expect(_table(battle).map((r) => r.$1), ['a', 'b', 'c']);
    });

    test('brings back what was being tapped', () {
      final battle = _battle(rate: 0.5);
      final BattleTap before = battle.tap;
      while (battle.tap == before) {
        _play(battle, {});
      }
      battle.undoRound();
      expect(battle.tap, before);
    });
  });

  group('tap misses or hits', () {
    test('starts from earlier putts', () {
      expect(_battle(rate: 0.7).tap, BattleTap.misses);
      expect(_battle(rate: 0.7).missedCount, 0);
      expect(_battle(rate: 0.3).tap, BattleTap.hits);
      expect(_battle(rate: 0.3).missedCount, 3);
      expect(_battle(rate: 0.5).tap, BattleTap.misses);
    });

    test('follows the battle both ways', () {
      final battle = _battle(rate: 0.7);
      for (int i = 0; i < 6; i++) {
        _play(battle, {});
      }
      expect(battle.tap, BattleTap.hits);
      expect(battle.missedCount, 3);
      for (int i = 0; i < 13; i++) {
        _play(battle, {'a', 'b', 'c'});
      }
      expect(battle.tap, BattleTap.misses);
    });

    test('one bad round does not turn it around', () {
      final battle = _battle(rate: 0.7);
      _play(battle, {});
      expect(battle.tap, BattleTap.misses);
    });

    test('the choice of the player sticks', () {
      final battle = _battle(rate: 0.9)..chooseTap(BattleTap.hits);
      expect(battle.missedCount, 3);
      for (int i = 0; i < 5; i++) {
        _play(battle, {'a', 'b', 'c'});
      }
      expect(battle.tap, BattleTap.hits);
    });

    test('changing it starts the round over', () {
      final battle = _battle()
        ..toggle('a')
        ..chooseTap(BattleTap.misses);
      expect(battle.missedCount, 0);
    });
  });
}
