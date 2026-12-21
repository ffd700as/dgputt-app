import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/round.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_event_database.dart';

class _Context extends Fake implements BuildContext {}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
  });

  late FakeEventDatabase db;

  /// Rounds can be added, never replaced.
  void rules(String path, Object? _) {
    if (path.contains('_dgputt2/') && db.read(path) != null) {
      throw StateError('permission denied');
    }
  }

  setUp(() {
    db = FakeEventDatabase()..rules = rules;
    for (final String uid in <String>['Ada', 'Bo']) {
      db.write('_players/$uid/rounds/0', <String, Object?>{
        'group': 1,
        'hitsPerSequence': <int>[4, 4, 4, 4, 4, 4],
        'puttsPerSequence': <int>[6, 6, 6, 6, 6, 6],
        'hitsPerDst': <int>[0, 4, 4, 4, 4, 4, 4, 0, 0, 0, 0, 0],
        'puttsPerDst': <int>[0, 6, 6, 6, 6, 6, 6, 0, 0, 0, 0, 0],
      });
    }
  });

  LeagueEventProvider phone({FormatConfig? stations}) {
    final EventFormat format = stations == null
        ? EventFormat.stormputt
        : EventFormat.stations;
    final List<LeaguePlayer> players = <LeaguePlayer>[
      for (final String uid in const <String>['Ada', 'Bo'])
        LeaguePlayer(
          uid: uid,
          displayName: uid,
          checkedIn: true,
          checkedOut: false,
          rounds: <Round>[Round(group: 1)],
        ),
    ];
    return LeagueEventProvider()
      ..eventRef = db.ref
      ..eventType = EventType.flex
      ..eventFormat = format
      ..activeEvent = LeagueEvent(
        id: 'e',
        title: 'Flex',
        format: format,
        formatConfig: stations,
      )
      ..players = players
      ..checkedInPlayers = players;
  }

  Future<List<String>> confirm(LeagueEventProvider phone) => phone
      .finishAndSaveRoundsForPlayers(phone.players, _Context(), 0)
      .then((r) => r.notSaved);

  List<Map<Object?, Object?>> saved(String uid) => <Map<Object?, Object?>>[
    for (final Object? r
        in (db.read('_dgputt2/$uid') as Map<Object?, Object?>? ?? const {})
            .values)
      r! as Map<Object?, Object?>,
  ];

  Map<Object?, Object?> eventRound(String uid) =>
      (db.read('_players/$uid/rounds')! as List).first as Map;

  test('the round is finished and in the statistics', () async {
    expect(await confirm(phone()), isEmpty);

    final Map<Object?, Object?> round = saved('Ada').single;
    expect(round['game'], 'stormputt');
    expect(round['score'], 24);
    expect(round['putts'], 36);
    expect(round['hitsPerDst'], <int>[0, 4, 4, 4, 4, 4, 4, 0, 0, 0, 0, 0]);
    expect(round['tags'], <String>['League']);
    expect(eventRound('Ada')['finished'], true);
    expect(eventRound('Ada').containsKey('savingKey'), false);
    expect(saved('_rounds').length, 2);
  });

  test('two phones at once, and again later, count it once', () async {
    expect(
      await Future.wait(<Future<List<String>>>[
        confirm(phone()),
        confirm(phone()),
      ]),
      <List<String>>[<String>[], <String>[]],
    );
    expect(await confirm(phone()), isEmpty);

    expect(saved('Ada').length, 1);
    expect(saved('Bo').length, 1);
    expect(eventRound('Ada').containsKey('savingKey'), false);
  });

  test('missing statistics are reported, and added by the next save', () async {
    db.rules = (String path, Object? value) {
      if (path.contains('_dgputt2/Bo')) throw StateError('offline');
      rules(path, value);
    };
    expect(await confirm(phone()), <String>['Bo']);
    expect(eventRound('Bo')['finished'], true);
    expect(saved('Bo'), isEmpty);
    bool pending(String uid) =>
        Round.fromJson(Map<String, dynamic>.from(eventRound(uid))).statsPending;
    expect(pending('Ada'), false);
    expect(pending('Bo'), true);

    db.rules = rules;
    expect(await confirm(phone()), isEmpty);
    expect(saved('Ada').length, 1);
    expect(saved('Bo').single['score'], 24);
    expect(eventRound('Bo').containsKey('savingKey'), false);
  });

  test('Stations rounds are repeated the same way', () async {
    const FormatConfig cfg = FormatConfig(
      id: 'custom',
      name: 'Friday',
      version: 1,
      distanceMode: StationDistanceMode.standard,
      roundEnd: RoundEnd.allStations,
      saveToStats: true,
      stations: <StationDef>[
        StationDef(key: 'A', distanceIndex: 1, putts: 6),
        StationDef(key: 'B', distanceIndex: 4, putts: 6),
      ],
    );
    db.rules = (String path, Object? value) {
      if (path.contains('_dgputt2/')) throw StateError('offline');
    };
    expect(await confirm(phone(stations: cfg)), <String>['Ada', 'Bo']);

    db.rules = rules;
    expect(await confirm(phone(stations: cfg)), isEmpty);
    expect(await confirm(phone(stations: cfg)), isEmpty);
    expect(saved('Ada').single['hits'], 8);
    expect(saved('Ada').single['stations'], isNotNull);
  });
}
