import 'package:dgputt/models/cornhole_models.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/round.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/league/views/event/views/register_score/components/register_score_scores.dart';
import 'package:dgputt/screens/league/views/event/views/register_score/register_score_view.dart';
import 'package:dgputt/services/league/round_save_result.dart';
import 'package:dgputt/theme/theme.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Records what Confirm saves instead of writing it.
class _Event extends LeagueEventProvider {
  final List<int> savedRounds = <int>[];

  RoundSaveResult saveResult = const RoundSaveResult();

  /// Runs while the save is under way, as the database listener would.
  VoidCallback? duringSave;

  @override
  Future<RoundSaveResult> finishAndSaveRoundsForPlayers(
    List<LeaguePlayer> playersToSave,
    BuildContext context,
    int roundIndex, {
    Set<String>? agreedDns,
  }) async {
    savedRounds.add(roundIndex);
    duringSave?.call();
    await Future<void>.delayed(const Duration(milliseconds: 500));
    return saveResult;
  }

  /// Times someone reached for the database to write a score.
  int writeAttempts = 0;

  @override
  DatabaseReference? get eventRef {
    writeAttempts++;
    return null;
  }

  void changed() => notifyListeners();
}

Round _round({required bool played, bool finished = false}) => Round(
  group: 1,
  finished: finished,
  putts: played ? 36 : 0,
  hits: played ? 18 : 0,
  puttsPerSequence: List<int>.filled(6, played ? 6 : 0),
  hitsPerSequence: List<int>.filled(6, played ? 3 : 0),
  puttsPerDst: List<int>.filled(12, 0),
  hitsPerDst: List<int>.filled(12, 0),
);

LeaguePlayer _player(String uid) => LeaguePlayer(
  uid: uid,
  displayName: uid,
  checkedIn: true,
  checkedOut: false,
  rounds: <Round>[_round(played: true), _round(played: false)],
);

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
  });

  _Event flexEvent() {
    final List<LeaguePlayer> players = [_player('Ada'), _player('Bo')];
    return _Event()
      ..uid = 'Bo'
      ..eventType = EventType.flex
      ..eventFormat = EventFormat.stormputt
      ..activeEvent = LeagueEvent(
        id: 'e',
        title: 'Flex',
        format: EventFormat.stormputt,
        allowsGrouping: true,
      )
      ..players = players
      ..checkedInPlayers = players
      ..rounds = 2
      ..currentRound = 1
      ..currentPlayerRound = 1
      ..registered = true
      ..checkedIn = true
      ..started = true
      ..ongoing = true;
  }

  /// Marks round 1 as saved for [uids], as the database listener would.
  void save(_Event event, List<String> uids) {
    for (final LeaguePlayer p in event.players) {
      if (uids.contains(p.uid)) p.rounds![0].finished = true;
    }
    event
      ..currentPlayerRound = uids.contains(event.uid) ? 2 : 1
      ..changed();
  }

  Future<void> open(WidgetTester tester, _Event event) async {
    tester.view.physicalSize = const Size(450, 1000);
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
          MaterialPageRoute<void>(builder: (_) => const RegisterScoreView()),
        );
    await tester.pumpAndSettle();
    expect(find.byType(RegisterScoreView), findsOneWidget);
  }

  testWidgets('leaves for the results when someone else confirms', (
    tester,
  ) async {
    final _Event event = flexEvent();
    await open(tester, event);
    save(event, ['Ada', 'Bo']);
    await tester.pumpAndSettle();
    expect(find.byType(RegisterScoreView), findsNothing);
    expect(find.text('Results'), findsOneWidget);
    expect(find.text('Round 1 is confirmed'), findsOneWidget);
  });

  testWidgets('an open Confirm dialog closes too', (tester) async {
    final _Event event = flexEvent();
    await open(tester, event);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    save(event, ['Ada', 'Bo']);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.byType(RegisterScoreView), findsNothing);
    expect(find.text('Results'), findsOneWidget);
    expect(event.savedRounds, isEmpty);
  });

  testWidgets('stays while someone in the group is not saved', (tester) async {
    final _Event event = flexEvent();
    await open(tester, event);
    save(event, ['Bo']);
    await tester.pumpAndSettle();
    expect(find.byType(RegisterScoreView), findsOneWidget);
  });

  testWidgets('confirms the round on screen, not the current one', (
    tester,
  ) async {
    final _Event event = flexEvent();
    await open(tester, event);
    // Bo is saved and moves on to round 2, Ada is still open in round 1.
    save(event, ['Bo']);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm and Save').last);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(event.savedRounds, [0]);
  });

  testWidgets('the one confirming leaves once, without the message', (
    tester,
  ) async {
    final _Event event = flexEvent();
    event.duringSave = () => save(event, ['Ada', 'Bo']);
    await open(tester, event);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm and Save').last);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(RegisterScoreView), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.byType(RegisterScoreView), findsNothing);
    expect(find.text('Results'), findsOneWidget);
    expect(find.text('Round 1 is confirmed'), findsNothing);
  });

  testWidgets('a confirm that missed statistics can be repeated', (
    tester,
  ) async {
    final _Event event = flexEvent()
      ..saveResult = const RoundSaveResult(notSaved: <String>['Ada']);
    event.duringSave = () => save(event, ['Ada', 'Bo']);
    Future<void> confirm() async {
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm and Save').last);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
    }

    await open(tester, event);
    await confirm();
    expect(find.byType(RegisterScoreView), findsOneWidget);

    event.saveResult = const RoundSaveResult();
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    await confirm();
    expect(event.savedRounds, [0, 0]);
    expect(find.byType(RegisterScoreView), findsNothing);
  });

  testWidgets('the TD stays to correct scores, with nothing to confirm', (
    tester,
  ) async {
    final _Event event = flexEvent()..openAdminRegisterScoreView(0);
    await open(tester, event);
    save(event, ['Ada']);
    await tester.pumpAndSettle();
    expect(find.text('Confirm').hitTestable(), findsOneWidget);
    save(event, ['Ada', 'Bo']);
    await tester.pumpAndSettle();
    expect(find.byType(RegisterScoreView), findsOneWidget);
    expect(find.text('Confirm').hitTestable(), findsNothing);
  });

  testWidgets('the TD can confirm again while statistics are missing', (
    tester,
  ) async {
    final _Event event = flexEvent()..openAdminRegisterScoreView(0);
    event.players.first.rounds![0].statsPending = true;
    save(event, ['Ada', 'Bo']);
    await open(tester, event);
    expect(find.text('Confirm').hitTestable(), findsOneWidget);
    event.players.first.rounds![0].statsPending = false;
    event.changed();
    await tester.pumpAndSettle();
    expect(find.text('Confirm').hitTestable(), findsNothing);
  });

  testWidgets('a saved player can no longer be changed', (tester) async {
    final _Event event = flexEvent();
    await open(tester, event);
    final dynamic scores = tester.state(find.byType(RegisterScoreScores));

    Future<int> writesOf(Future<dynamic> Function() action) async {
      // Ada is first in the group.
      event
        ..activePlayerIndex = 0
        ..writeAttempts = 0;
      await action();
      final int writes = event.writeAttempts;
      await tester.pumpAndSettle();
      return writes;
    }

    expect(await writesOf(() => scores.setScore(6)), greaterThan(0));
    expect(await writesOf(() => scores.goBack()), greaterThan(0));
    save(event, ['Ada']);
    await tester.pumpAndSettle();
    expect(await writesOf(() => scores.setScore(6)), 0);
    expect(await writesOf(() => scores.goBack()), 0);
  });

  group('bracket match', () {
    /// Ada beats Bo in a match that is played but not confirmed.
    _Event bracketEvent() {
      Map<String, dynamic> side(String uid, int hits) => <String, dynamic>{
        'uid': uid,
        'displayName': uid,
        'sequences': List<int>.filled(6, hits),
        'puttsPerSequence': List<int>.filled(6, 6),
        'score': hits * 6,
        'members': <Map<String, dynamic>>[],
      };
      return flexEvent()
        ..eventType = EventType.bracket
        ..matchesPerRound = <int, List<CornholeMatch>>{
          0: <CornholeMatch>[
            CornholeMatch(
              id: 'm-A01',
              player1: side('Ada', 4),
              player2: side('Bo', 2),
              finished: false,
              started: true,
            ),
          ],
        };
    }

    void confirmMatch(_Event event) {
      event.matchesPerRound[0]!.single.finished = true;
      event.changed();
    }

    Future<void> pressConfirm(WidgetTester tester) async {
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm and Save').last);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
    }

    testWidgets('leaves, dialog and all, when someone else confirms', (
      tester,
    ) async {
      final _Event event = bracketEvent();
      await open(tester, event);
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      confirmMatch(event);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(RegisterScoreView), findsNothing);
      expect(find.text('Results'), findsOneWidget);
      expect(find.text('The match is confirmed'), findsOneWidget);
      expect(event.savedRounds, isEmpty);
    });

    testWidgets('stays while the match is decided but not confirmed', (
      tester,
    ) async {
      final _Event event = bracketEvent();
      await open(tester, event);
      event.changed();
      await tester.pumpAndSettle();
      expect(find.byType(RegisterScoreView), findsOneWidget);
    });

    testWidgets('the one confirming leaves once, without the message', (
      tester,
    ) async {
      final _Event event = bracketEvent();
      event.duringSave = () => confirmMatch(event);
      await open(tester, event);
      await pressConfirm(tester);
      expect(find.byType(RegisterScoreView), findsNothing);
      expect(find.text('Results'), findsOneWidget);
      expect(find.text('The match is confirmed'), findsNothing);
    });

    testWidgets('a confirm that missed statistics can be repeated', (
      tester,
    ) async {
      final _Event event = bracketEvent()
        ..saveResult = const RoundSaveResult(notSaved: <String>['Ada']);
      event.duringSave = () => confirmMatch(event);
      await open(tester, event);
      await pressConfirm(tester);
      expect(find.byType(RegisterScoreView), findsOneWidget);

      event.saveResult = const RoundSaveResult();
      // The error message covers nothing once it has timed out.
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
      await pressConfirm(tester);
      expect(event.savedRounds, [0, 0]);
      expect(find.byType(RegisterScoreView), findsNothing);
    });

    testWidgets('the TD confirms the round on screen', (tester) async {
      final _Event event = bracketEvent()
        ..currentRound = 2
        ..openAdminRegisterScoreForExactMatch(roundIndex: 0, matchId: 'm-A01');
      await open(tester, event);
      await pressConfirm(tester);
      expect(event.savedRounds, [0]);
    });

    testWidgets('a player can confirm again while statistics are missing', (
      tester,
    ) async {
      final _Event event = bracketEvent();
      final CornholeMatch match = event.matchesPerRound[0]!.single;
      event.matchesPerRound[0] = <CornholeMatch>[
        CornholeMatch(
          id: match.id,
          player1: match.player1,
          player2: match.player2,
          finished: true,
          statsPending: true,
        ),
      ];
      await open(tester, event);
      await pressConfirm(tester);
      expect(event.savedRounds, [0]);
    });

    testWidgets('the TD stays, with nothing to confirm', (tester) async {
      final _Event event = bracketEvent()
        ..currentRound = 2
        ..openAdminRegisterScoreForExactMatch(roundIndex: 0, matchId: 'm-A01');
      await open(tester, event);
      confirmMatch(event);
      await tester.pumpAndSettle();
      expect(find.byType(RegisterScoreView), findsOneWidget);
      expect(find.text('Confirm').hitTestable(), findsNothing);
    });
  });
}
