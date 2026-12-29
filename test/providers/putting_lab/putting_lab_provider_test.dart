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
}
