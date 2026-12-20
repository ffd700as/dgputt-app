import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/round.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/td_tools_page_view.dart';
import 'package:dgputt/theme/theme.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../helpers/fake_event_database.dart';

FormatConfig _cfg(String name, {RoundEnd? roundEnd}) =>
    FormatConfig.starter(name: name).copyWith(roundEnd: roundEnd);

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
  });

  late FakeEventDatabase db;
  setUp(() => db = FakeEventDatabase());

  /// A Flex event whose rounds have [putts] entered.
  LeagueEventProvider event(
    List<int> putts, {
    Map<int, FormatConfig>? own,
    bool started = true,
  }) {
    final List<LeaguePlayer> players = <LeaguePlayer>[
      LeaguePlayer(
        uid: 'Ada',
        displayName: 'Ada',
        checkedIn: true,
        checkedOut: false,
        rounds: <Round>[for (final int p in putts) Round(putts: p)],
      ),
    ];
    return LeagueEventProvider()
      ..eventRef = db.ref
      ..eventType = EventType.flex
      ..eventFormat = EventFormat.stations
      ..started = started
      ..activeEvent = LeagueEvent(
        id: 'e',
        title: 'Flex',
        format: EventFormat.stations,
        formatConfig: _cfg('Short'),
        roundFormats: own,
      )
      ..players = players
      ..checkedInPlayers = players
      ..rounds = putts.length
      ..currentRound = 1;
  }

  List<String?> names(LeagueEventProvider e, int rounds) => <String?>[
    for (int i = 0; i < rounds; i++) e.formatConfigForRound(i)?.name,
  ];

  test('only the edited round changes, and it is what is stored', () async {
    final LeagueEventProvider e = event([0, 0, 0]);
    await e.updateRoundFormat(rounds: [1], config: _cfg('Long'));
    expect(names(e, 3), ['Short', 'Long', 'Short']);

    final LeagueEvent stored = LeagueEvent.fromJson(<String, dynamic>{
      'format': 'stations',
      'formatConfig': Map<String, dynamic>.from(
        db.read('formatConfig')! as Map,
      ),
      'roundFormats': db.read('roundFormats'),
    });
    expect(
      [for (int i = 0; i < 3; i++) stored.formatConfigForRound(i)?.name],
      ['Short', 'Long', 'Short'],
    );
  });

  test('a new round starts with the format of the newest one', () async {
    final LeagueEventProvider e = event([36, 0]);
    await e.updateRoundFormat(rounds: [1], config: _cfg('Long'));
    expect(names(e, 3), ['Short', 'Long', 'Long']);
  });

  test('a round with scores keeps its format', () async {
    final LeagueEventProvider e = event([36, 0]);
    await expectLater(
      e.updateRoundFormat(rounds: [0], config: _cfg('Long')),
      throwsStateError,
    );
    expect(db.writes, isEmpty);
  });

  test('the win condition only changes for the whole event', () async {
    final FormatConfig time = _cfg('Time', roundEnd: RoundEnd.time);
    await expectLater(
      event([0, 0]).updateRoundFormat(rounds: [1], config: time),
      throwsStateError,
    );
    final LeagueEventProvider single = event([0]);
    await single.updateRoundFormat(rounds: [0], config: time);
    expect(names(single, 1), ['Time']);
  });

  test(
    'after deleting a round the next one follows the round before',
    () async {
      final LeagueEventProvider e = event([36, 0]);
      await e.updateRoundFormat(rounds: [1], config: _cfg('Long'));
      await e.deleteRoundFromEvent();
      expect(names(e, 2), ['Short', 'Short']);
    },
  );

  test(
    'the starting format locks at the start and covers rounds sharing it',
    () {
      expect(event([0], started: false).startingFormatLocked, isFalse);
      expect(event([0]).startingFormatLocked, isTrue);
      expect(event([0, 0, 0], own: {1: _cfg('Long')}).startingFormatRounds, [
        0,
        2,
      ]);
    },
  );

  testWidgets('each round page shows its own format', (tester) async {
    tester.view.physicalSize = const Size(1000, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider<LeagueEventProvider>.value(
        value: event([36, 0], own: {0: _cfg('Long')}),
        child: MaterialApp(
          theme: theme(tester.view),
          home: const Scaffold(body: Column(children: [TdToolsPageView()])),
        ),
      ),
    );
    await tester.pump();
    expect(find.textContaining('Format: Short'), findsOneWidget);
    expect(find.text('Edit'), findsOneWidget);

    await tester.drag(find.byType(PageView), const Offset(800, 0));
    await tester.pumpAndSettle();
    expect(find.textContaining('Format: Long'), findsOneWidget);
    expect(find.text('View'), findsOneWidget);
    expect(find.text('Locked, the round has scores'), findsOneWidget);
  });
}
