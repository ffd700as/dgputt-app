import 'dart:async';

import 'package:dgputt/models/experiment.dart';
import 'package:dgputt/providers/putting_lab/putting_lab_provider.dart';
import 'package:dgputt/services/putting_lab/putting_lab_service.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_event_database.dart';

/// Reads that are answered with what was stored when they were asked.
class _SlowService extends PuttingLabService {
  _SlowService(DatabaseReference root, this.answer)
    : super(uid: 'me', root: root);

  final Future<void> Function() answer;

  @override
  Future<LabContent> fetchLab() async {
    final LabContent lab = await super.fetchLab();
    await answer();
    return lab;
  }
}

void main() {
  late FakeEventDatabase database;
  late PuttingLabProvider lab;
  Completer<void>? slow;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    slow = null;
    database = FakeEventDatabase()
      ..write('_putterCatalog', {
        'makers': {'discraft': 'Discraft'},
        'plastics': {'z': 'Big Z'},
        'molds': {
          'luna': {
            'maker': 'discraft',
            'name': 'Luna',
            'plastics': ['z'],
          },
        },
      });
    lab = PuttingLabProvider(
      createService: () => _SlowService(database.ref, () async => slow?.future),
      timeout: const Duration(milliseconds: 50),
    );
    await lab.load();
  });

  LabExperiment experiment(String id, {bool count = false}) => LabExperiment(
    id: id,
    parameter: LabParameter.stance,
    options: const [LabOption('Straddle'), LabOption('Knee')],
    distances: const [4],
    puttsPerSet: 5,
    order: LabOrder.balancedSets,
    createdAt: 1,
    countInProgress: count,
  );

  LabSession session(String id) => LabSession(
    id: id,
    run: 1,
    startedAt: 1,
    finishedAt: DateTime.now().millisecondsSinceEpoch,
    puttsPerSet: 5,
    sets: const [
      (option: 0, distanceIndex: 4, hits: 4),
      (option: 1, distanceIndex: 4, hits: 3),
    ],
  );

  test('a slow reload does not undo what was done meanwhile', () async {
    slow = Completer<void>();
    final Future<void> reload = lab.load();
    await lab.saveExperiment(experiment('e1'));
    lab.recordSession('e1', session('s1'));
    slow!.complete();
    await reload;
    expect(lab.experiment('e1')!.sessions.single.id, 's1');

    // With nothing changed here, a load brings what another phone has saved.
    database.write('_puttLab/me/experiments/e2', experiment('e2').toJson());
    await lab.load();
    expect(lab.experiments.map((LabExperiment e) => e.id), contains('e2'));
  });

  test('a putter the player has is not added twice', () async {
    final String id = await lab.addPutter('My mold', 'Soft');
    await lab.setNickname(id, ' Old faithful ');
    await lab.retire(id);
    Future<void> check({required bool retired, required String name}) async {
      expect(lab.allPutters.single.retired, retired);
      expect(lab.allPutters.single.name, name);
      // The same as what is saved.
      await lab.load();
      expect(lab.allPutters.single.retired, retired);
      expect(lab.allPutters.single.name, name);
    }

    await check(retired: true, name: 'Old faithful');
    expect(await lab.addPutter('my mold', 'soft'), id);
    await lab.setNickname(id, '');
    await check(retired: false, name: 'My mold Soft');
  });

  test('without a connection a change is made here, and saved later', () async {
    final Completer<void> offline = database.offline = Completer<void>();
    final String id = await lab.addPutter('luna', 'z');
    expect(await lab.addPutter('luna', 'z'), id);
    await lab.saveExperiment(experiment('e1'));
    expect(lab.putters.single.name, 'Luna Big Z');
    expect(lab.experiment('e1'), isNotNull);
    expect(lab.isWaiting, isTrue);
    expect(database.read('_putters'), isNull);

    offline.complete();
    await pumpEventQueue();
    expect(lab.isWaiting, isFalse);
    expect((database.read('_putters/me')! as Map).keys, [id]);
    expect(database.read('_puttLab/me/experiments/e1'), isNotNull);
  });

  test('a change that is turned down is not made', () async {
    database.failing = true;
    await expectLater(lab.saveExperiment(experiment('e1')), throwsStateError);
    await expectLater(lab.addPutter('luna', 'z'), throwsStateError);
    expect(lab.experiments, isEmpty);
    expect(lab.putters, isEmpty);
    expect(lab.isWaiting, isFalse);
  });

  group('deleting an experiment', () {
    setUp(() async {
      await lab.saveExperiment(experiment('e1', count: true));
      lab.recordSession('e1', session('s1'));
      await pumpEventQueue();
      expect(database.read('_dgputt2'), isNull);
    });

    void isCounted() {
      expect(database.read('_puttLab'), isNull);
      expect(database.read('_dgputt2/me/s1/putts'), 10);
      expect(database.read('_dgputt2/me/s1/hits'), 7);
    }

    test('counts the putts that were not in Progress yet', () async {
      await lab.deleteExperiment('e1');
      expect(lab.experiments, isEmpty);
      isCounted();
    });

    test('counts them without a connection too', () async {
      final Completer<void> offline = database.offline = Completer<void>();
      await lab.deleteExperiment('e1');
      expect(lab.experiments, isEmpty);
      offline.complete();
      await pumpEventQueue();
      isCounted();
      expect(lab.isWaiting, isFalse);
    });

    test('keeps it when they cannot be counted', () async {
      database.failing = true;
      await expectLater(lab.deleteExperiment('e1'), throwsStateError);
      expect(lab.experiment('e1'), isNotNull);
      expect(database.read('_puttLab/me/sessions/e1/s1'), isNotNull);
    });
  });
}
