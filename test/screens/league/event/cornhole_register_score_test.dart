import 'package:dgputt/components/games/score_buttons.dart';
import 'package:dgputt/models/cornhole_models.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/round.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/league/views/event/cornhole/cornhole_register_score.dart';
import 'package:dgputt/services/league/cornhole_match_service.dart';
import 'package:dgputt/services/league/round_save_result.dart';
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

class _Event extends LeagueEventProvider {
  int statsSaves = 0;
  RoundSaveResult saveResult = const RoundSaveResult();

  @override
  Future<RoundSaveResult> finishAndSaveRoundsForPlayers(
    List<LeaguePlayer> playersToSave,
    BuildContext context,
    int roundIndex, {
    Set<String>? agreedDns,
  }) async {
    statsSaves++;
    return saveResult;
  }
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
    signInAs('Ada');
  });

  late FakeEventDatabase db;
  late _Event event;

  Map<String, dynamic> side(
    String uid,
    List<int> hits,
    int score, [
    List<String> members = const <String>[],
  ]) => <String, dynamic>{
    'uid': uid,
    'displayName': uid,
    'sequences': hits,
    'score': score,
    'winner': false,
    if (members.isNotEmpty)
      'members': <Map<String, dynamic>>[
        for (final String m in members)
          <String, dynamic>{'uid': m, 'displayName': m},
      ],
  };

  /// Opens Ada against Bo, with Ada one set from winning.
  Future<void> open(
    WidgetTester tester, {
    List<int> ada = const <int>[2, 2, 2],
    List<int> bo = const <int>[0, 0, 0],
    bool doublesAsTd = false,
    bool rated = false,
  }) async {
    int points(List<int> hits) =>
        hits.fold(0, (int sum, int h) => sum + const <int>[0, 1, 3][h]);
    db = FakeEventDatabase()
      ..write('matches', <String, dynamic>{
        '0': <String, dynamic>{
          'm-A01': <String, dynamic>{
            'id': 'm-A01',
            'nextMatchId': 'm-B01',
            'nextSlot': 'A',
            'starterUid': 'Ada',
            'player1': side('Ada', ada, points(ada), <String>[
              if (doublesAsTd) ...<String>['Ada', 'Cy'],
            ]),
            'player2': side('Bo', bo, points(bo), <String>[
              if (doublesAsTd) ...<String>['Bo', 'Di'],
            ]),
            'started': true,
            'finished': false,
          },
        },
        '1': <String, dynamic>{
          'm-B01': <String, dynamic>{'id': 'm-B01'},
        },
      });
    final Map<int, List<CornholeMatch>> matches = CornholeMatchService(
      eventRef: db.ref,
    ).parseMatches(db.read('matches'));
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
    event = _Event()
      ..uid = 'Ada'
      ..eventRef = db.ref
      ..eventType = EventType.bracket
      ..eventFormat = EventFormat.cornhole
      ..playerMode = doublesAsTd ? PlayerMode.doubles : PlayerMode.singles
      ..activeEvent = LeagueEvent(
        id: 'e',
        title: 'Cornhole',
        format: EventFormat.cornhole,
        ratingEnabled: rated,
      )
      ..players = players
      ..checkedInPlayers = players
      ..matchesPerRound = matches
      ..currentRound = 1;

    tester.view.physicalSize = const Size(600, 1400);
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
          home: const Scaffold(body: Text('Results')),
        ),
      ),
    );
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .push(
          MaterialPageRoute<void>(
            builder: (_) => Scaffold(
              body: CornholeRegisterScore(
                match: matches[0]!.single,
                roundIndex: 0,
                isAdminOverride: doublesAsTd,
              ),
            ),
          ),
        );
    await tester.pumpAndSettle();
  }

  Future<void> enter(WidgetTester tester, int hits) async {
    tester.widget<ScoreButtons>(find.byType(ScoreButtons)).setScore!(hits);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
  }

  Future<void> finish(WidgetTester tester) async {
    tester.widget<ScoreButtons>(find.byType(ScoreButtons)).finishGame!();
    await tester.pumpAndSettle();
  }

  testWidgets('a score saved on the other phone meanwhile is kept', (
    tester,
  ) async {
    await open(tester, ada: const <int>[2], bo: const <int>[0]);
    // Bo's phone saves a 1 right before Ada's 2 reaches the database.
    db.beforeNextTransaction = () {
      db
        ..write('matches/0/m-A01/player2/sequences', <int>[0, 1])
        ..write('matches/0/m-A01/player2/score', 1);
    };

    await enter(tester, 2);

    expect(db.read('matches/0/m-A01/player1/sequences'), <int>[2, 2]);
    expect(db.read('matches/0/m-A01/player1/score'), 6);
    expect(db.read('matches/0/m-A01/player2/sequences'), <int>[0, 1]);
    expect(db.read('matches/0/m-A01/player2/score'), 1);
  });

  testWidgets('a match played to the end is saved and the winner moves on', (
    tester,
  ) async {
    await open(tester);
    await enter(tester, 2);
    expect(db.read('matches/0/m-A01/finished'), false);
    await enter(tester, 0);
    expect(db.read('matches/0/m-A01/finished'), true);
    expect(db.read('matches/0/m-A01/player1/winner'), true);
    expect(db.read('matches/1/m-B01/player1/uid'), 'Ada');

    await finish(tester);
    expect(event.statsSaves, 1);
    expect(find.text('Results'), findsOneWidget);
  });

  testWidgets('Finish stays on the screen when the match is not saved', (
    tester,
  ) async {
    await open(tester);
    await enter(tester, 2);
    await enter(tester, 0);
    db.write('matches/0/m-A01', null);

    await finish(tester);

    expect(event.statsSaves, 0);
    expect(find.byType(CornholeRegisterScore), findsOneWidget);
    expect(find.textContaining('Failed to update match'), findsOneWidget);
  });

  testWidgets('Finish stays on the screen when statistics are missing', (
    tester,
  ) async {
    await open(tester);
    await enter(tester, 2);
    await enter(tester, 0);
    event.saveResult = const RoundSaveResult(notSaved: <String>['Bo']);
    await finish(tester);
    expect(find.byType(CornholeRegisterScore), findsOneWidget);

    event.saveResult = const RoundSaveResult();
    await finish(tester);
    expect(event.statsSaves, 2);
    expect(find.text('Results'), findsOneWidget);
  });

  testWidgets('Finish saves the statistics when the winner can\'t move on', (
    tester,
  ) async {
    await open(tester);
    await enter(tester, 2);
    await enter(tester, 0);
    db.unanswered = (String path) =>
        path == 'matches' || path.startsWith('matches/1');

    tester.widget<ScoreButtons>(find.byType(ScoreButtons)).finishGame!();
    await tester.pump(const Duration(seconds: 16));
    await tester.pump(const Duration(seconds: 16));
    await tester.pumpAndSettle();

    expect(event.statsSaves, 1);
    expect(find.text('Results'), findsOneWidget);
  });

  /// Bo's phone presses Save & Finish.
  void savedByBo() => db.write('matches/0/m-A01/confirmed', true);

  testWidgets('the other players get Done when one has saved', (tester) async {
    await open(tester);
    await enter(tester, 2);
    await enter(tester, 0);
    expect(find.text('Save & Finish'), findsOneWidget);

    savedByBo();
    await tester.pumpAndSettle();

    expect(find.byType(ScoreButtons), findsNothing);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Results'), findsOneWidget);
    expect(event.statsSaves, 0);
  });

  testWidgets('the rating changes show above Done', (tester) async {
    await open(tester, rated: true);
    // Bo's phone enters the last scores and saves.
    db.write('matches/0/m-A01', <Object?, Object?>{
      ...db.read('matches/0/m-A01')! as Map,
      'player1': side('Ada', const <int>[2, 2, 2, 2], 12),
      'player2': side('Bo', const <int>[0, 0, 0, 0], 0),
      'finished': true,
      'confirmed': true,
    });
    await tester.pumpAndSettle();
    expect(find.text('Done'), findsOneWidget);
    expect(find.textContaining('when they are ready'), findsOneWidget);

    db.write('matches/0/m-A01/ratingSummary', <String, dynamic>{
      'player1': <String, dynamic>{'old': 1500, 'new': 1506, 'delta': 6},
      'player2': <String, dynamic>{'old': 1541, 'new': 1540, 'delta': -1},
    });
    await tester.pumpAndSettle();

    expect(find.textContaining('when they are ready'), findsNothing);
    expect(find.text('1500 -> 1506'), findsOneWidget);
    expect(find.text('+6'), findsOneWidget);
    expect(find.text('1541 -> 1540'), findsOneWidget);
    expect(find.text('-1'), findsOneWidget);
    expect(
      tester.getCenter(find.text('-1')).dy,
      lessThan(tester.getCenter(find.text('Done')).dy),
    );
  });

  testWidgets('Go Back can\'t change a match another player just saved', (
    tester,
  ) async {
    await open(tester);
    await enter(tester, 2);
    await enter(tester, 0);
    // Ada taps before her phone hears that Bo saved.
    db.silent = true;
    savedByBo();
    tester.widget<ScoreButtons>(find.byType(ScoreButtons)).goBack!();
    await tester.pumpAndSettle();

    expect(db.read('matches/0/m-A01/finished'), true);
    expect(db.read('matches/0/m-A01/player1/sequences'), <int>[2, 2, 2, 2]);
  });

  testWidgets('a save that lands late still leaves Finish for statistics', (
    tester,
  ) async {
    await open(tester);
    await enter(tester, 2);
    await enter(tester, 0);
    final Object? match = db.read('matches/0/m-A01');
    db.write('matches/0/m-A01', null);
    await finish(tester);
    db.write('matches/0/m-A01', <Object?, Object?>{
      ...match! as Map,
      'confirmed': true,
    });
    await tester.pumpAndSettle();

    expect(find.text('Done'), findsNothing);
    await finish(tester);
    expect(event.statsSaves, 1);
  });

  testWidgets('a saved match can\'t be undone while statistics are missing', (
    tester,
  ) async {
    await open(tester);
    await enter(tester, 2);
    await enter(tester, 0);
    event.saveResult = const RoundSaveResult(notSaved: <String>['Bo']);
    await finish(tester);

    expect(db.read('matches/0/m-A01/confirmed'), true);
    expect(find.text('Save & Finish'), findsOneWidget);
    expect(
      tester.widget<ScoreButtons>(find.byType(ScoreButtons)).goBack,
      isNull,
    );
  });

  testWidgets('undo takes back the last score', (tester) async {
    await open(tester);
    await enter(tester, 2);
    await enter(tester, 0);
    tester.widget<ScoreButtons>(find.byType(ScoreButtons)).goBack!();
    await tester.pumpAndSettle();

    expect(db.read('matches/0/m-A01/player1/sequences'), <int>[2, 2, 2]);
    expect(db.read('matches/0/m-A01/finished'), false);
  });

  testWidgets('the same score can be entered again right after an undo', (
    tester,
  ) async {
    await open(tester);
    await enter(tester, 2);
    await enter(tester, 0);
    // The next tap comes before the screen hears that the undo is stored.
    db.silent = true;
    tester.widget<ScoreButtons>(find.byType(ScoreButtons)).goBack!();
    await tester.pumpAndSettle();
    expect(db.read('matches/0/m-A01/player1/sequences'), <int>[2, 2, 2]);

    await enter(tester, 2);

    expect(db.read('matches/0/m-A01/player1/sequences'), <int>[2, 2, 2, 2]);
  });

  testWidgets('a doubles walkover takes both teammates through', (
    tester,
  ) async {
    await open(tester, ada: const [], bo: const [], doublesAsTd: true);
    await tester.tap(find.byTooltip('Cancel / walkover'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Walkover to').first);
    await tester.pumpAndSettle();

    List<Object?> members(String path) => <Object?>[
      for (final Object? m in db.read(path) as List? ?? const <Object?>[])
        (m! as Map)['uid'],
    ];
    expect(members('matches/0/m-A01/player1/members'), <String>['Ada', 'Cy']);
    expect(members('matches/1/m-B01/player1/members'), <String>['Ada', 'Cy']);
  });
}
