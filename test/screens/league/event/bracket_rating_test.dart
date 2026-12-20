import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/league/views/event/views/bracket/bracket_view.dart';
import 'package:dgputt/services/league/cornhole_match_service.dart';
import 'package:dgputt/theme/theme.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../helpers/fake_event_database.dart';
import '../../../helpers/fake_firebase_auth.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
    signInAs('Ada');
  });

  Map<String, dynamic> side(String uid, List<int> hits, int score) =>
      <String, dynamic>{
        'uid': uid,
        'displayName': uid,
        'sequences': hits,
        'score': score,
        'winner': score > 10,
        'members': <Map<String, dynamic>>[
          <String, dynamic>{'uid': uid, 'displayName': uid},
        ],
      };

  Future<void> open(WidgetTester tester, {required bool rated}) async {
    final FakeEventDatabase db = FakeEventDatabase()
      ..write('matches', <String, dynamic>{
        '0': <String, dynamic>{
          'm-A01': <String, dynamic>{
            'id': 'm-A01',
            'shortId': 'A1',
            'number': 1,
            'player1': side('Ada', const <int>[2, 2, 2, 2], 12),
            'player2': side('Bo', const <int>[0, 1, 0, 0], 1),
            'started': true,
            'finished': true,
            if (rated)
              'ratingSummary': <String, dynamic>{
                'player1': <String, dynamic>{
                  'old': 1500,
                  'new': 1506,
                  'delta': 6,
                },
                'player2': <String, dynamic>{
                  'old': 1541,
                  'new': 1540,
                  'delta': -1,
                },
              },
          },
        },
      });
    final List<LeaguePlayer> players = <LeaguePlayer>[
      for (final String uid in const <String>['Ada', 'Bo'])
        LeaguePlayer(uid: uid, displayName: uid, checkedIn: true),
    ];
    final LeagueEventProvider event = LeagueEventProvider()
      ..uid = 'Ada'
      ..eventRef = db.ref
      ..eventType = EventType.bracket
      ..eventFormat = EventFormat.cornhole
      ..activeEvent = LeagueEvent(
        id: 'e',
        title: 'Cornhole',
        format: EventFormat.cornhole,
      )
      ..players = players
      ..checkedInPlayers = players
      ..currentRound = 1
      ..matchesPerRound = CornholeMatchService(eventRef: db.ref)
          .parseMatches(db.read('matches'));

    // A narrow phone, where the card is tightest.
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<LeagueEventProvider>.value(value: event),
          ChangeNotifierProvider<SettingsProvider>(
            create: (_) => SettingsProvider(),
          ),
        ],
        child: MaterialApp(
          theme: theme(tester.view),
          home: const Scaffold(body: BracketView()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a rated match shows how both ratings changed', (tester) async {
    await open(tester, rated: true);

    expect(find.text('Rating 1506'), findsOneWidget);
    expect(find.text('(+6)'), findsOneWidget);
    expect(find.text('Rating 1540'), findsOneWidget);
    expect(find.text('(-1)'), findsOneWidget);
  });

  testWidgets('an unrated match shows no rating', (tester) async {
    await open(tester, rated: false);

    expect(find.text('Match A1'), findsOneWidget);
    expect(find.textContaining('Rating'), findsNothing);
  });

  testWidgets('a player in the summary shows the change over the event', (
    tester,
  ) async {
    await open(tester, rated: true);
    await tester.tap(find.text('Summary'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bo'));
    await tester.pumpAndSettle();

    // In the header, and on the match below it.
    expect(find.text('Rating 1540'), findsNWidgets(2));
    expect(find.text('(-1)'), findsNWidgets(2));
  });
}
