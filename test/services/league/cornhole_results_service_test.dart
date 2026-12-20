import 'package:dgputt/models/cornhole_models.dart';
import 'package:dgputt/services/league/cornhole_results_service.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_event_database.dart';

class _Context extends Fake implements BuildContext {}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
  });

  late FakeEventDatabase db;

  setUp(() {
    db = FakeEventDatabase();
    // Rounds can be added, never replaced.
    db.rules = (String path, Object? _) {
      if (path.contains('_dgputt2/') && db.read(path) != null) {
        throw StateError('permission denied');
      }
    };
  });

  Map<String, dynamic> side(String uid, int score) => <String, dynamic>{
    'uid': uid,
    'displayName': uid,
    'sequences': <int>[2, 1],
    'score': score,
    'winner': score > 3,
  };

  Future<List<String>> save() =>
      CornholeResultsService(
        eventRef: db.ref,
        dstIndex: 2,
        logger: (_) {},
      ).saveRound(
        matches: <CornholeMatch>[
          CornholeMatch(
            id: 'm',
            player1: side('Ada', 4),
            player2: side('Bo', 3),
          ),
        ],
        targetUids: <String>{'Ada', 'Bo'},
        roundIndex: 0,
        context: _Context(),
        onProgress: (_) {},
      );

  int rounds(String uid) =>
      (db.read('_dgputt2/$uid') as Map<Object?, Object?>? ?? const {}).length;

  test('two phones finishing at once save each round once', () async {
    final List<List<String>> results = await Future.wait(<Future<List<String>>>[
      save(),
      save(),
    ]);

    expect(results, <List<String>>[<String>[], <String>[]]);
    expect(rounds('Ada'), 1);
    expect(rounds('Bo'), 1);
    expect(rounds('_rounds'), 2);
    expect(db.read('_players/Ada/rounds/0'), <String, Object?>{
      'finished': true,
    });
  });

  test('finishing again adds nothing', () async {
    await save();
    expect(await save(), isEmpty);
    expect(rounds('Ada'), 1);
  });

  test('a failed save is reported, and can be repeated', () async {
    final void Function(String, Object?) rules = db.rules!;
    db.rules = (String path, Object? value) {
      if (path.contains('_dgputt2/Bo')) throw StateError('offline');
      rules(path, value);
    };
    expect(await save(), <String>['Bo']);
    expect(rounds('Ada'), 1);
    expect(rounds('Bo'), 0);

    db.rules = rules;
    expect(await save(), isEmpty);
    expect(rounds('Ada'), 1);
    expect(rounds('Bo'), 1);
  });
}
