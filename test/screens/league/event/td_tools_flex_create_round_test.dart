import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/round.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/create_new_round.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/td_tools_page_view.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/theme/theme.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

void main() {
  // The provider's services look up Firebase when created. Nothing here
  // reads or writes data.
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
  });

  LeaguePlayer player(String uid, List<bool> finished) => LeaguePlayer(
    uid: uid,
    displayName: uid,
    checkedIn: true,
    checkedOut: false,
    rounds: [
      for (final bool f in finished) Round(finished: f, putts: f ? 36 : 0),
    ],
  );

  Future<void> pump(WidgetTester tester, List<LeaguePlayer> players) async {
    // Wide, because the test font is much wider than the app's.
    tester.view.physicalSize = const Size(1000, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final LeagueEventProvider event = LeagueEventProvider()
      ..eventType = EventType.flex
      ..activeEvent = LeagueEvent(id: 'e', title: 'Flex')
      ..players = players
      ..checkedInPlayers = players
      ..rounds = players.first.rounds!.length
      ..currentRound = 1;

    await tester.pumpWidget(
      ChangeNotifierProvider<LeagueEventProvider>.value(
        value: event,
        child: MaterialApp(
          theme: theme(tester.view),
          home: const Scaffold(body: Column(children: [TdToolsPageView()])),
        ),
      ),
    );
    await tester.pump();
  }

  void expectCanCreateRound(WidgetTester tester, int round) {
    expect(find.text('Create Round $round'), findsOneWidget);
    final AppButton button = tester.widget<AppButton>(
      find.descendant(
        of: find.byType(CreateNewRound),
        matching: find.byType(AppButton),
      ),
    );
    expect(button.disabled, isFalse);
  }

  testWidgets('Flex: a round can be created while some still play', (
    tester,
  ) async {
    await pump(tester, [
      player('Ada', [true]),
      player('Bo', [false]),
    ]);
    expectCanCreateRound(tester, 2);
  });

  testWidgets('Flex: a round can be created once everyone has saved', (
    tester,
  ) async {
    await pump(tester, [
      player('Ada', [true]),
      player('Bo', [true]),
    ]);
    expect(find.text('Round 1 saved'), findsOneWidget);
    expectCanCreateRound(tester, 2);
  });

  testWidgets('missing statistics can be saved, on any round', (tester) async {
    final LeaguePlayer ada = player('Ada', [true, false]);
    ada.rounds!.first.statsPending = true;
    await pump(tester, [ada]);
    expect(find.text('Save missing statistics'), findsNothing);
    await tester.drag(find.byType(PageView), const Offset(800, 0));
    await tester.pumpAndSettle();
    expect(find.text('Save missing statistics'), findsOneWidget);
  });

  testWidgets('Flex: a saved round before the last offers no new round', (
    tester,
  ) async {
    await pump(tester, [
      player('Ada', [true, false]),
    ]);
    await tester.drag(find.byType(PageView), const Offset(800, 0));
    await tester.pumpAndSettle();
    expect(find.text('Round 1 saved'), findsOneWidget);
    expect(find.text('Create Round 2'), findsNothing);
  });
}
