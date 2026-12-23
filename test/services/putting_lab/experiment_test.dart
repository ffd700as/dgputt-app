import 'package:dgputt/models/battle_record.dart';
import 'package:dgputt/models/experiment.dart';
import 'package:dgputt/models/putter.dart';
import 'package:dgputt/services/putting_lab/best_chance.dart';
import 'package:dgputt/services/putting_lab/experiment_result.dart';
import 'package:dgputt/services/putting_lab/putting_lab_service.dart';
import 'package:dgputt/services/putting_lab/test_advice.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_event_database.dart';

LabExperiment experiment({
  String id = 'e1',
  LabOrder order = LabOrder.balancedSets,
  List<int> distances = const [4],
  int puttsPerSet = 5,
  int options = 2,
}) => LabExperiment(
  id: id,
  parameter: LabParameter.putter,
  options: [
    const LabOption('Luna', putterId: 'p1'),
    const LabOption('Aviar', putterId: 'p2'),
    for (int i = 2; i < options; i++) LabOption('Option ${labLetters[i]}'),
  ],
  distances: distances,
  puttsPerSet: puttsPerSet,
  order: order,
  createdAt: 1,
);

LabSession session(
  List<LabSet> sets, {
  String id = 's1',
  int run = 1,
  int puttsPerSet = 5,
}) => LabSession(
  id: id,
  run: run,
  startedAt: 1,
  finishedAt: 2,
  puttsPerSet: puttsPerSet,
  sets: sets,
);

/// [a], [b] and those of [more] options went in of [putts], at 10 a set.
LabResult result(int a, int b, int putts, [List<int> more = const []]) =>
    LabResult(options: 2 + more.length, [
      session(puttsPerSet: 10, [
        for (final (int option, int hits) in [a, b, ...more].indexed)
          for (int i = 0; i < putts ~/ 10; i++)
            (
              option: option,
              distanceIndex: 4,
              hits: (hits - 10 * i).clamp(0, 10),
            ),
      ]),
    ]);

void main() {
  group('order', () {
    String plan(LabExperiment e, int sets) =>
        [for (int i = 0; i < sets; i++) labLetters[e.plan(i).option]].join();

    test('follows the pattern it promises', () {
      expect(plan(experiment(), 8), 'ABBAABBA');
      expect(plan(experiment(order: LabOrder.alternatingSets), 4), 'ABAB');
      expect(plan(experiment(puttsPerSet: 1), 8), 'ABBAABBA');
      expect(
        plan(experiment(order: LabOrder.oneAtATime), 22),
        '${'A' * 10}${'B' * 10}AA',
      );
    });

    test('follows it with many options too', () {
      expect(plan(experiment(options: 3), 12), 'ABCCBAABCCBA');
      expect(
        plan(experiment(options: 3, order: LabOrder.alternatingSets), 6),
        'ABCABC',
      );
      expect(
        plan(experiment(options: 3, order: LabOrder.oneAtATime), 31),
        '${'A' * 10}${'B' * 10}${'C' * 10}A',
      );
      expect(LabOrder.balancedSets.example(2), 'ABBA');
      expect(LabOrder.balancedSets.example(3), 'ABCCBA');
      expect(LabOrder.balancedSets.example(6), 'ABC…CBA');
    });

    test('random with many options has each once in every round', () {
      final LabExperiment e = experiment(
        options: 10,
        order: LabOrder.randomSets,
      );
      final String all = plan(e, 1000);
      final Map<String, int> first = {};
      for (int i = 0; i < 1000; i += 10) {
        final String round = all.substring(i, i + 10);
        expect((round.split('')..sort()).join(), labLetters);
        first.update(round[0], (int n) => n + 1, ifAbsent: () => 1);
      }
      expect(first.length, 10);
      expect(first.values.every((int n) => n < 25), isTrue);
    });

    test('random is even in every four, varied, and always the same', () {
      final LabExperiment e = experiment(order: LabOrder.randomSets);
      final String all = plan(e, 400);
      expect(plan(e, 400), all);
      final Map<String, int> blocks = {};
      for (int i = 0; i < 400; i += 4) {
        final String block = all.substring(i, i + 4);
        expect('A'.allMatches(block).length, 2);
        blocks.update(block, (int n) => n + 1, ifAbsent: () => 1);
      }
      expect(blocks.length, 6);
      expect(blocks.values.every((int n) => n > 5), isTrue);
      expect(plan(e.nextRun(), 400), isNot(all));
    });

    test('putt by putt, every two putts have one with each putter', () {
      for (final LabOrder order in [
        LabOrder.balancedSets,
        LabOrder.alternatingSets,
        LabOrder.randomSets,
      ]) {
        final String all = plan(experiment(order: order, puttsPerSet: 1), 200);
        final List<String> pairs = [
          for (int i = 0; i < 200; i += 2) all.substring(i, i + 2),
        ];
        expect(pairs.toSet().difference({'AB', 'BA'}), isEmpty);
        if (order.isRandom) {
          expect(pairs.where((String p) => p == 'AB').length, closeTo(50, 20));
        }
      }
    });

    test('every order is even for all options at every distance', () {
      for (final (LabOrder order, int options) in [
        for (final LabOrder o in LabOrder.values) ...[(o, 2), (o, 5)],
      ]) {
        final LabExperiment e = experiment(
          options: options,
          order: order,
          distances: [2, 4, 6],
          puttsPerSet: 10,
        );
        final Map<(int, int), int> sets = {};
        // A multiple of every block length, times three distances.
        for (int i = 0; i < 600 * options; i++) {
          final ({int option, int distanceIndex}) at = e.plan(i);
          sets.update(
            (at.option, at.distanceIndex),
            (int n) => n + 1,
            ifAbsent: () => 1,
          );
        }
        expect(sets.values, List.filled(3 * options, 200), reason: order.name);
      }
    });
  });

  group('verdict', () {
    test('needs enough putts, and as many with each', () {
      expect(result(0, 0, 0).verdict, LabVerdict.open);
      expect(result(40, 0, 40).verdict, LabVerdict.open);
      final LabResult uneven = LabResult(options: 2, [
        session([
          for (int i = 0; i < 19; i++)
            (option: i % 2, distanceIndex: 4, hits: i.isEven ? 5 : 0),
        ]),
      ]);
      expect(uneven.verdict, LabVerdict.open);
      // An answer does not go away in the middle of the next round.
      final LabResult further = LabResult(options: 2, [
        session([
          for (int i = 0; i < 21; i++)
            (option: i % 2, distanceIndex: 4, hits: i.isEven ? 5 : 0),
        ]),
      ]);
      expect(further.verdict, LabVerdict.winner);
    });

    test('names a winner', () {
      final LabResult r = result(190, 160, 240);
      expect(r.verdict, LabVerdict.winner);
      expect(r.leader, 0);
      expect(r.progress, 1);
    });

    test('takes more of a lead with more options', () {
      expect(result(190, 160, 240).verdict, LabVerdict.winner);
      expect(
        result(190, 160, 240, [160, 160, 160, 160]).verdict,
        LabVerdict.open,
      );
      expect(result(214, 213, 300, [212]).verdict, LabVerdict.noDifference);
      expect(result(214, 213, 300, [190]).verdict, LabVerdict.open);
    });

    test('calls it even only when a real difference is ruled out', () {
      expect(result(214, 213, 300).verdict, LabVerdict.noDifference);
      expect(result(43, 42, 60).verdict, LabVerdict.open);
    });

    test('while open it is on the way, never there', () {
      final LabResult r = result(117, 102, 150);
      expect(r.verdict, LabVerdict.open);
      expect(r.progress, inExclusiveRange(0, 1));
      expect(r.puttsLeft % 10, 0);
      expect(r.puttsLeft, greaterThan(0));
      expect(result(0, 0, 0).progress, 0);
      expect(result(0, 0, 0).puttsLeft, 300);
      expect(result(330, 304, 500).puttsLeft, 50);
      expect(result(20, 20, 20).errorOf(0), greaterThan(0));
    });
  });

  group('the chance of being best', () {
    List<int> percent(List<int> hits, int putts) => [
      for (final double c in bestChances(
        hits,
        List<int>.filled(hits.length, putts),
      ))
        (100 * c).round(),
    ];

    // The same as an independent calculation in Python.
    test('grows with the lead and with the putts', () {
      expect(percent([52, 44, 41], 64), [82, 13, 5]);
      expect(percent([97, 80, 76], 120), [97, 3, 1]);
      expect(percent([16, 15, 14, 13, 12, 10], 20), [32, 24, 18, 13, 9, 4]);
      expect(percent([79, 70, 68, 66, 64, 60], 100).first, 76);
    });

    test('is shared when nothing sets them apart', () {
      expect(percent([0, 0, 0, 0], 0), [25, 25, 25, 25]);
      expect(result(8, 8, 10).leader, isNull);
      expect(percent([500, 500], 500), [50, 50]);
    });

    test('ranks also when one has had a set less', () {
      final LabResult r = LabResult(options: 3, [
        session([
          (option: 0, distanceIndex: 4, hits: 2),
          (option: 1, distanceIndex: 4, hits: 5),
          (option: 2, distanceIndex: 4, hits: 3),
          (option: 2, distanceIndex: 4, hits: 3),
        ]),
      ]);
      expect(r.ranking, [1, 2, 0]);
      expect(r.leader, 1);
      expect(r.verdict, LabVerdict.open);
    });
  });

  test('the advice on how much it takes', () {
    // Simulated: 75% with 2, 43% with 6 and 31% with 10 options.
    expect(TestAdvice.battleWin(2, 20), closeTo(0.75, 0.01));
    expect(TestAdvice.battleWin(6, 20), closeTo(0.43, 0.01));
    expect(TestAdvice.battleWin(10, 20), closeTo(0.31, 0.01));
    expect(TestAdvice.puttsForAnswer(2), 600);
    expect(TestAdvice.puttsForAnswer(10), 8500);
  });

  test('the race ends at the result and is only told when even', () {
    final List<LabSession> sessions = [
      for (int i = 0; i < 3; i++)
        session(id: 's$i', [
          for (int j = 0; j < 100; j++)
            (option: j % 2, distanceIndex: 4, hits: j % 6),
        ]),
    ];
    final List<LabResult> race = LabResult.race(sessions, options: 2);
    expect(race.length, 40);
    expect(race.every((LabResult r) => r.putts[0] == r.putts[1]), isTrue);
    expect(race.first.putts, [10, 10]);
    expect(race.last.putts, [750, 750]);
    expect(race.last.hits, LabResult(sessions, options: 2).hits);
    expect(LabResult.race([], options: 2), isEmpty);
  });

  group('storage', () {
    late FakeEventDatabase database;
    late PuttingLabService service;

    setUp(() {
      database = FakeEventDatabase();
      service = PuttingLabService(uid: 'me', root: database.ref);
    });

    final LabSession played = session([
      (option: 0, distanceIndex: 4, hits: 5),
      (option: 1, distanceIndex: 4, hits: 0),
      (option: 1, distanceIndex: 6, hits: 3),
    ]);

    test('an experiment comes back with its sessions', () async {
      await service.saveExperiment(experiment(distances: [4, 6]));
      await service.saveSession('e1', played);
      await service.saveExperiment(
        LabExperiment.fromJson('e1', {
          ...experiment(distances: [4, 6]).toJson(),
          'guess': 1,
          'sealed': true,
        }, null)!,
      );
      final LabExperiment e = (await service.fetchLab()).experiments.single;
      expect(e.title, 'Luna or Aviar');
      expect(e.options[1].putterId, 'p2');
      expect(e.distances, [4, 6]);
      expect(e.sealed, isTrue);
      expect(e.guess, 1);
      expect(e.current.single.sets, played.sets);
      expect(e.nextRun().guess, isNull);
      expect(e.nextRun().current, isEmpty);
      expect(e.nextRun().sessionsOf(1), hasLength(1));

      await service.saveSession('e1', played.copyWith(sets: []));
      expect((await service.fetchLab()).experiments.single.sessions, isEmpty);
      await service.saveSession('e1', played);
      await service.deleteExperiment('e1');
      expect((await service.fetchLab()).experiments, isEmpty);
      expect(database.read('_puttLab/me/sessions'), isNull);
    });

    test('one from before there could be more than two is still there', () {
      final Map<String, Object?> old = experiment().toJson()
        ..remove('options')
        ..['a'] = {'name': 'Luna', 'putter': 'p1'}
        ..['b'] = {'name': 'Aviar', 'putter': 'p2'}
        ..['guess'] = 2;
      final LabExperiment e = LabExperiment.fromJson('e1', old, {
        's1': played.toJson(),
      })!;
      expect(e.title, 'Luna or Aviar');
      expect(e.options[1].putterId, 'p2');
      expect(e.guess, e.guessedNone);
      expect(e.finished, isFalse);
      expect(e.current.single.sets, played.sets);
    });

    test('ten options come back in order, finished or not', () async {
      final LabExperiment ten = experiment(options: 10);
      await service.saveExperiment(ten.copyWith(finished: true));
      final LabSession all = session([
        for (int i = 0; i < 10; i++) (option: i, distanceIndex: 4, hits: i % 6),
      ]);
      await service.saveSession('e1', all);
      final LabExperiment e = (await service.fetchLab()).experiments.single;
      expect(e.title, 'Luna, Aviar and 8 more');
      expect(e.finished, isTrue);
      expect(e.nextRun().finished, isFalse);
      expect(e.current.single.sets, all.sets);
      expect(experiment(options: 3).title, 'Luna, Aviar or Option C');
    });

    test('a session is one round in Progress, by distance', () async {
      await service.saveSession('e1', played);
      await service.countSession('e1', played);
      final Map round = database.read('_dgputt2/me/s1')! as Map;
      expect(round['putts'], 15);
      expect(round['hits'], 8);
      expect((round['puttsPerDst'] as List)[4], 10);
      expect((round['hitsPerDst'] as List)[6], 3);
      expect((database.read('_dgputt2/_rounds/s1')! as Map)['user'], 'me');
      expect(database.read('_puttLab/me/sessions/e1/s1/counted'), isTrue);
    });

    test('a round that was already saved is not a failure', () async {
      await service.saveSession('e1', played);
      database.write('_dgputt2/me/s1', {'putts': 15});
      database.rules = (String path, Object? value) {
        if (path.startsWith('_dgputt2')) throw StateError('denied');
      };
      await service.countSession('e1', played);
      expect(database.read('_puttLab/me/sessions/e1/s1/counted'), isTrue);
    });

    test('a putter the player has is not added twice', () async {
      const PutterCatalog none = PutterCatalog(molds: {}, plastics: {});
      final String id = await service.own(
        const [],
        moldId: 'My mold',
        plasticId: 'Soft',
      );
      await service.setNickname(id, 'Old faithful');
      await service.retire(id);
      List<Putter> mine = await service.fetchPutters(none);
      expect(mine.single.retired, isTrue);
      expect(mine.single.name, 'Old faithful');
      expect(mine.single.fullName, 'My mold Soft');
      expect(await service.own(mine, moldId: 'my mold', plasticId: 'soft'), id);
      await service.setNickname(id, '');
      mine = await service.fetchPutters(none);
      expect(mine.single.retired, isFalse);
      expect(mine.single.name, 'My mold Soft');
    });
  });

  test('what a putter has done in battles', () {
    BattleRecord battle(String id, int distance, Map<String, int> hits) =>
        BattleRecord(
          id: id,
          finishedAt: int.parse(id),
          distanceIndex: distance,
          rounds: 20,
          hits: hits,
        );
    final List<BattleRecord> battles = [
      battle('1', 4, {'a': 16, 'b': 16, 'c': 10}),
      battle('3', 6, {'a': 5, 'b': 9, 'c': 7}),
      battle('2', 4, {'b': 12, 'c': 11, 'd': 3}),
    ];
    final PutterStats a = PutterStats('a', battles);
    expect(a.battles.map((BattleRecord b) => b.id), ['3', '1']);
    expect((a.hits, a.putts, a.titles), (21, 40, 1));
    expect(a.byDistance, {4: (16, 20), 6: (5, 20)});
    expect(battles[0].isShared('a'), isTrue);
    expect(battles[1].placeOf('a'), 3);
    expect(PutterStats('b', battles, distanceIndex: 4).titles, 2);
    expect(PutterStats('nobody', battles).rate, isNull);
  });
}
