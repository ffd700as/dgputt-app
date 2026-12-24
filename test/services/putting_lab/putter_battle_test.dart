import 'dart:convert';

import 'package:dgputt/models/experiment.dart';
import 'package:dgputt/services/putting_lab/putter_battle.dart';
import 'package:flutter_test/flutter_test.dart';

PutterBattle _battle({
  List<String> putters = const ['a', 'b', 'c'],
  int rounds = 20,
  double rate = 0.7,
  int each = 1,
}) => PutterBattle(
  putterIds: putters,
  distanceIndex: 4,
  plannedRounds: rounds,
  expectedRate: rate,
  puttsEach: each,
);

int _tapped(PutterBattle battle) =>
    battle.putterIds.where((String id) => battle.taps.tapsOf(id) > 0).length;

PutterBattle _stances({
  LabOrder order = LabOrder.balancedSets,
  int rounds = 10,
}) => PutterBattle(
  putterIds: ['A', 'B', 'C'],
  names: const {'A': 'Straddle', 'B': 'Staggered', 'C': 'Knee'},
  parameter: LabParameter.stance,
  distanceIndex: 4,
  plannedRounds: rounds,
  puttsEach: 5,
  order: order,
  hidden: true,
  expectedRate: 0.7,
);

PutterBattle _reopened(PutterBattle battle) =>
    PutterBattle.fromJson(jsonDecode(jsonEncode(battle.toJson())))!;

/// Saves a round where only [hits] went in, whatever is being tapped.
void _play(PutterBattle battle, Set<String> hits) {
  for (final String id in battle.hits.keys) {
    if ((battle.taps.hitsOf(id) == 0) == hits.contains(id)) battle.tapOn(id);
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
      ..tapOn('b')
      ..chooseTap(BattleTap.hits)
      ..saveRound();
    expect(battle.rounds, 2);
    expect(battle.hits, {'a': 2, 'b': 0, 'c': 0});
    expect(_tapped(battle), 0);
  });

  group('undo', () {
    test('brings back the round as it was tapped', () {
      final battle = _battle();
      _play(battle, {'a', 'c'});
      battle.undo();
      expect(battle.rounds, 0);
      expect(battle.hits, {'a': 0, 'b': 0, 'c': 0});
      expect(battle.taps.hitsOf('b'), 0);
      expect(_tapped(battle), 1);
      expect(battle.canUndo, isFalse);
    });

    test('works after the last round, and does nothing before the first', () {
      final battle = _battle(rounds: 1)..undo();
      _play(battle, {'c'});
      battle.undo();
      expect(battle.isOver, isFalse);
      expect(_table(battle).map((r) => r.$1), ['a', 'b', 'c']);
    });

    test('brings back what was being tapped', () {
      final battle = _battle(rate: 0.5);
      final BattleTap before = battle.taps.tap;
      while (battle.taps.tap == before) {
        _play(battle, {});
      }
      battle.undo();
      expect(battle.taps.tap, before);
    });
  });

  group('tap misses or hits', () {
    test('starts from earlier putts', () {
      expect(_battle(rate: 0.7).taps.tap, BattleTap.misses);
      expect(_battle(rate: 0.7).taps.saveLabel, 'Save, all in');
      expect(_battle(rate: 0.3).taps.tap, BattleTap.hits);
      expect(_battle(rate: 0.3).taps.saveLabel, 'Save, all missed');
      expect(_battle(rate: 0.5).taps.tap, BattleTap.misses);
    });

    test('follows the battle both ways', () {
      final battle = _battle(rate: 0.7);
      for (int i = 0; i < 6; i++) {
        _play(battle, {});
      }
      expect(battle.taps.tap, BattleTap.hits);
      expect(battle.taps.saveLabel, 'Save, all missed');
      for (int i = 0; i < 13; i++) {
        _play(battle, {'a', 'b', 'c'});
      }
      expect(battle.taps.tap, BattleTap.misses);
    });

    test('one bad round does not turn it around', () {
      final battle = _battle(rate: 0.7);
      _play(battle, {});
      expect(battle.taps.tap, BattleTap.misses);
    });

    test('the choice of the player sticks', () {
      final battle = _battle(rate: 0.9)..chooseTap(BattleTap.hits);
      expect(battle.taps.saveLabel, 'Save, all missed');
      for (int i = 0; i < 5; i++) {
        _play(battle, {'a', 'b', 'c'});
      }
      expect(battle.taps.tap, BattleTap.hits);
    });

    test('changing it starts the round over', () {
      final battle = _battle()
        ..tapOn('a')
        ..chooseTap(BattleTap.misses);
      expect(_tapped(battle), 0);
    });
  });

  group('five of each putter', () {
    test('every tap is one more miss, and after the last it starts over', () {
      final battle = _battle(each: 5);
      for (int i = 0; i < 2; i++) {
        battle.tapOn('a');
      }
      expect(battle.taps.hitsOf('a'), 3);
      expect(battle.taps.saveLabel, 'Save, 2 missed');
      for (int i = 0; i < 4; i++) {
        battle.tapOn('a');
      }
      expect(battle.taps.saveLabel, 'Save, all in');
    });

    test('counts every putt', () {
      final battle = _battle(each: 5)
        ..tapOn('a')
        ..tapOn('a')
        ..tapOn('b')
        ..saveRound();
      expect(battle.hits, {'a': 3, 'b': 4, 'c': 5});
      expect(battle.totalPutts, 15);
      expect(battle.toRecord('x').putts, 5);
      expect(_reopened(battle).hits, battle.hits);
      battle.undo();
      expect(battle.taps.tapsOf('a'), 2);
    });

    test('tapping hits starts from none', () {
      final battle = _battle(each: 5)
        ..chooseTap(BattleTap.hits)
        ..tapOn('a')
        ..saveRound();
      expect(battle.hits, {'a': 1, 'b': 0, 'c': 0});
    });
  });

  group('set by set', () {
    List<int> order(PutterBattle b) => [for (final t in b.turns) t.option];

    test('the round is saved with its last set', () {
      final battle = _stances()
        ..addSet(4)
        ..addSet(2);
      expect((battle.rounds, battle.turn), (0, 2));
      expect(battle.totalHits, 0);
      battle.addSet(3);
      expect((battle.rounds, battle.turn), (1, 0));
      expect(battle.hits, {'A': 4, 'B': 2, 'C': 3});
      // Balanced: the next one starts at the other end.
      expect(order(battle), [2, 1, 0]);
      battle.addSet(5);
      expect(battle.turns.first, (option: 2, hits: 5));
    });

    test('undo takes back a set at a time, into the round before', () {
      final battle = _stances();
      [4, 2, 3, 5].forEach(battle.addSet);
      battle.undo();
      expect((battle.rounds, battle.turn), (1, 0));
      battle.undo();
      expect((battle.rounds, battle.turn), (0, 2));
      expect(battle.totalHits, 0);
      battle
        ..undo()
        ..undo()
        ..undo();
      expect((battle.turn, battle.canUndo), (0, false));
    });

    test('random has every option in every round, also when reopened', () {
      final battle = _stances(order: LabOrder.randomSets);
      [4, 2, 3, 5].forEach(battle.addSet);
      final PutterBattle again = _reopened(battle);
      expect(again.hidden, isTrue);
      expect(again.turns, battle.turns);
      expect(again.hits, battle.hits);
      for (int round = 1; round < 9; round++) {
        expect(order(battle).toSet(), {0, 1, 2});
        while (battle.rounds == round) {
          battle.addSet(1);
        }
      }
    });

    test('is over after the planned rounds', () {
      final battle = _stances(rounds: 1);
      [4, 2, 3, 5].forEach(battle.addSet);
      expect(battle.isOver, isTrue);
      expect(battle.totalHits, 9);
    });
  });

  test('a battle left before there could be more putts with each opens', () {
    Map<String, Object?> old(String parameter, List<String> ids) => {
      'putters': ids,
      'distanceIndex': 4,
      'plannedRounds': 20,
      'expectedRate': 0.7,
      'usualRate': null,
      'countInProgress': true,
      'parameter': parameter,
      'names': parameter == 'putter' ? {} : {'A': 'Straddle', 'B': 'Knee'},
      'rounds': [
        {
          'missed': [ids[0]],
          'tap': 'misses',
          'chosen': false,
        },
        {
          'missed': [ids[0]],
          'tap': 'hits',
          'chosen': true,
        },
      ],
      'now': {
        'missed': [ids[1]],
        'tap': 'misses',
        'chosen': false,
      },
    };
    PutterBattle open(Map<String, Object?> json) =>
        PutterBattle.fromJson(jsonDecode(jsonEncode(json)))!;
    final PutterBattle putters = open(old('putter', ['a', 'b']));
    expect(putters.hits, {'a': 0, 'b': 2});
    expect(putters.taps.hitsOf('b'), 0);
    final PutterBattle stances = open(old('stance', ['A', 'B']));
    expect(stances.hits, {'A': 0, 'B': 2});
    expect((stances.rounds, stances.turn), (2, 0));
  });
}
