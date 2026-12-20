import 'package:dgputt/models/cornhole_models.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/round.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/td_tools_page_view.dart';
import 'package:dgputt/screens/league/views/event/cornhole/components/td_tools/cornhole_td_tools_page_view.dart';
import 'package:dgputt/services/league/stations/round_format_groups.dart';
import 'package:dgputt/theme/theme.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/fake_event_database.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
  });

  late FakeEventDatabase db;
  setUp(() => db = FakeEventDatabase());

  LeagueEventProvider event(
    EventFormat format, {
    List<int> putts = const <int>[0, 0, 0],
  }) {
    final bool cornhole = format == EventFormat.cornhole;
    final List<LeaguePlayer> players = <LeaguePlayer>[
      for (final String name in const ['Ada', 'Bo'])
        LeaguePlayer(
          uid: name,
          displayName: name,
          checkedIn: true,
          checkedOut: false,
          rounds: <Round>[for (final int p in putts) Round(putts: p)],
        ),
    ];
    return LeagueEventProvider()
      ..eventRef = db.ref
      ..eventType = cornhole ? EventType.classic : EventType.flex
      ..eventFormat = format
      ..started = true
      ..activeEvent = LeagueEvent(
        id: 'e',
        title: 'Event',
        format: format,
        started: true,
        rounds: putts.length,
        stormPuttPutts: cornhole ? null : 36,
        dstIndex: cornhole ? 2 : null,
      )
      ..players = players
      ..checkedInPlayers = players
      ..rounds = putts.length
      ..currentRound = 1;
  }

  CornholeMatch match({int score = 0, String opponent = 'Bo'}) =>
      CornholeMatch.fromJson(<String, dynamic>{
        'id': '1',
        'player1': {
          'uid': 'Ada',
          'displayName': 'Ada',
          'score': score,
          'sequences': [if (score > 0) 2],
        },
        'player2': {'uid': opponent, 'displayName': opponent, 'score': 0},
      });

  List<int?> values(LeagueEvent e, int rounds) => <int?>[
    for (int i = 0; i < rounds; i++) e.roundValueFor(i),
  ];

  for (final (EventFormat format, String key, int from, int to) in const [
    (EventFormat.stormputt, 'stormPuttPutts', 36, 18),
    (EventFormat.cornhole, 'dstIndex', 2, 5),
  ]) {
    group(format.name, () {
      test('only the edited round changes, also as stored', () async {
        final LeagueEventProvider e = event(format);
        await e.updateRoundValue(rounds: [1], value: to);
        expect(values(e.activeEvent!, 4), [from, to, from, from]);
        final LeagueEvent stored = LeagueEvent.fromJson(<String, dynamic>{
          'format': format.name,
          key: db.read(key),
          'roundFormats': db.read('roundFormats'),
        });
        expect(values(stored, 4), [from, to, from, from]);
        expect(
          values(
            LeagueEvent.fromJson(Map<String, dynamic>.from(stored.toJson())),
            4,
          ),
          [from, to, from, from],
        );
      });

      test('a new round starts with the newest value', () async {
        final LeagueEventProvider e = event(format);
        await e.updateRoundValue(rounds: [2], value: to);
        expect(values(e.activeEvent!, 4), [from, from, to, to]);
        // What older app versions read.
        expect(db.read(key), to);
      });

      test('editing the starting value leaves other rounds alone', () async {
        final LeagueEventProvider e = event(format);
        await e.updateRoundValue(rounds: [1], value: to);
        final int other = format == EventFormat.cornhole ? 7 : to;
        await e.editEvent(startingValue: other);
        final LeagueEvent stored = LeagueEvent.fromJson(<String, dynamic>{
          'format': format.name,
          key: db.read(key),
          'roundFormats': db.read('roundFormats'),
        });
        expect(values(stored, 3), [other, to, other]);
      });
    });
  }

  test('a StormPutt round needs its own putts', () async {
    final LeagueEventProvider e = event(EventFormat.stormputt);
    await e.updateRoundValue(rounds: [1], value: 18);
    final LeagueEvent a = e.activeEvent!;
    expect(a.totalPuttsRequiredForRound(0), 36);
    expect(a.totalPuttsRequiredForRound(1), 18);
    expect(a.requiredPuttsPerStationForRound(1), [3, 3, 3, 3, 3, 3]);
    expect(e.inRound(1, () => e.totalPuttsRequired), 18);
    expect(roundValuesText(a, (v) => '$v'), 'Rounds 1 and 3: 36, Round 2: 18');
  });

  test('a round with scores is locked, a walkover does not lock it', () async {
    final LeagueEventProvider storm = event(
      EventFormat.stormputt,
      putts: [36, 0],
    );
    await expectLater(
      storm.updateRoundValue(rounds: [0], value: 18),
      throwsStateError,
    );
    final LeagueEventProvider corn = event(EventFormat.cornhole)
      ..matchesPerRound = {
        0: [match(score: 11)],
        1: [match(score: 11, opponent: 'BYE')],
      };
    await expectLater(
      corn.updateRoundValue(rounds: [0], value: 5),
      throwsStateError,
    );
    expect(db.writes, isEmpty);
    await corn.updateRoundValue(rounds: [1], value: 5);
    expect(corn.dstIndexForRound(1), 5);
  });

  test('after deleting a round the next follows the one before', () async {
    for (final EventFormat format in const [
      EventFormat.stormputt,
      EventFormat.cornhole,
    ]) {
      final bool cornhole = format == EventFormat.cornhole;
      final LeagueEventProvider e = event(format, putts: [0, 0]);
      await e.updateRoundValue(rounds: [1], value: cornhole ? 5 : 18);
      await (cornhole ? e.deleteCornholeRound() : e.deleteRoundFromEvent());
      final int start = cornhole ? 2 : 36;
      expect(values(e.activeEvent!, 2), [start, start]);
    }
  });

  Future<void> pump(
    WidgetTester tester,
    LeagueEventProvider e,
    Widget page,
  ) async {
    tester.view.physicalSize = const Size(1000, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<LeagueEventProvider>.value(value: e),
          ChangeNotifierProvider<SettingsProvider>(
            create: (_) => SettingsProvider(),
          ),
        ],
        child: MaterialApp(
          theme: theme(tester.view),
          home: Scaffold(body: Column(children: [page])),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('StormPutt: the round page picks 18 or 36', (tester) async {
    final LeagueEventProvider e = event(EventFormat.stormputt, putts: [36, 0]);
    await pump(tester, e, const TdToolsPageView());
    expect(find.text('Format: 36 putts'), findsOneWidget);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('18 putts'));
    await tester.pumpAndSettle();
    expect(find.text('Format: 18 putts'), findsOneWidget);
    expect(values(e.activeEvent!, 2), [36, 18]);

    await tester.drag(find.byType(PageView), const Offset(800, 0));
    await tester.pumpAndSettle();
    expect(find.text('Format: 36 putts'), findsOneWidget);
    expect(find.text('Locked, the round has scores'), findsOneWidget);
    expect(find.text('Edit'), findsNothing);
  });

  testWidgets('Cornhole: the round page picks the distance', (tester) async {
    final LeagueEventProvider e = event(EventFormat.cornhole, putts: [0])
      ..matchesPerRound = {
        0: [match()],
      };
    final List<String> dst = SettingsProvider().dst;
    await pump(tester, e, const CornholeTdToolsPageView());
    expect(find.text('Distance: ${dst[2]}'), findsOneWidget);
    await tester.tap(find.text('Edit').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(dst[5]).last);
    await tester.pumpAndSettle();
    expect(find.text('Distance: ${dst[5]}'), findsOneWidget);
    expect(db.read('dstIndex'), 5);
  });

  testWidgets('Cornhole: the checklist before the start has it too', (
    tester,
  ) async {
    final LeagueEventProvider e = event(EventFormat.cornhole, putts: [0])
      ..started = false;
    e.activeEvent!.started = false;
    await pump(tester, e, const CornholeTdToolsPageView());
    expect(find.textContaining('Distance: '), findsOneWidget);
  });
}
