import 'package:dgputt/models/cornhole_models.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/round.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/league/views/event/views/register_score/components/register_score_scores.dart';
import 'package:dgputt/screens/league/views/event/views/register_score/register_score_view.dart';
import 'package:dgputt/theme/theme.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Event extends LeagueEventProvider {
  @override
  DatabaseReference? get eventRef => null;

  /// What the database listener does with the round after every save: back
  /// to the event's current round, unless the TD is editing.
  void scoreSaved() {
    if (!adminRegisterScoreView) regRound = currentRound - 1;
    notifyListeners();
  }
}

FormatConfig _format(StationOrder order) => FormatConfig(
  id: 'custom',
  name: 'Stations',
  version: 1,
  stations: [
    for (int i = 0; i < 6; i++)
      StationDef(
        key: 'S${i + 1}',
        putts: 5,
        distanceIndex: 1 + i,
        weight: 5 + i,
      ),
  ],
  distanceMode: StationDistanceMode.standard,
  roundEnd: RoundEnd.allStations,
  stationOrder: order,
);

LeaguePlayer _player(String uid, {bool firstSaved = false}) => LeaguePlayer(
  uid: uid,
  displayName: uid,
  checkedIn: true,
  checkedOut: false,
  rounds: <Round>[
    for (int i = 0; i < 2; i++)
      Round(
        group: 1,
        finished: i == 0 && firstSaved,
        putts: 0,
        hits: 0,
        puttsPerSequence: <int>[],
        hitsPerSequence: <int>[],
        puttsPerDst: List<int>.filled(12, 0),
        hitsPerDst: List<int>.filled(12, 0),
      ),
  ],
);

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
  });

  _Event newEvent(EventType type, {Map<int, FormatConfig>? roundFormats}) {
    final List<LeaguePlayer> players = [
      _player('Ada', firstSaved: type == EventType.flex),
      _player('Bo', firstSaved: type == EventType.flex),
    ];
    return _Event()
      ..uid = 'Bo'
      ..eventType = type
      ..eventFormat = EventFormat.stations
      ..activeEvent = LeagueEvent(
        id: 'e',
        title: 'Stations',
        format: EventFormat.stations,
        allowsGrouping: true,
        formatConfig: _format(StationOrder.byMakes),
        roundFormats: roundFormats,
      )
      ..players = players
      ..checkedInPlayers = players
      ..rounds = 2
      ..currentRound = 1
      ..currentPlayerRound = type == EventType.flex ? 2 : 1
      ..registered = true
      ..checkedIn = true
      ..started = true
      ..ongoing = true;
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
          home: const RegisterScoreView(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Everyone starts on the last station, and it stays by their names once
  /// the first score is in.
  Future<void> expectStationsStay(
    WidgetTester tester,
    _Event event, {
    required int round,
  }) async {
    await open(tester, event);
    expect(find.textContaining('S6 · '), findsNWidgets(2));
    event.players.first.rounds![round]
      ..hitsPerSequence = <int>[3]
      ..puttsPerSequence = <int>[5];
    event.scoreSaved();
    await tester.pumpAndSettle();
    expect(find.text('Attempt 1'), findsOneWidget);
    expect(find.textContaining('S6 · '), findsNWidgets(2));
  }

  testWidgets('classic: stations stay by the names after a score', (
    tester,
  ) async {
    final _Event event = newEvent(EventType.classic)
      ..preparePlayerRegisterScoreContext();
    await expectStationsStay(tester, event, round: 0);
  });

  testWidgets('TD editing: stations stay by the names after a score', (
    tester,
  ) async {
    final _Event event = newEvent(
      EventType.classic,
      roundFormats: {0: _format(StationOrder.inOrder)},
    )..openAdminRegisterScoreView(1);
    await expectStationsStay(tester, event, round: 1);
  });

  testWidgets('flex: a later round keeps its own format after a score', (
    tester,
  ) async {
    final _Event event = newEvent(
      EventType.flex,
      roundFormats: {0: _format(StationOrder.inOrder)},
    )..preparePlayerRegisterScoreContext();
    await expectStationsStay(tester, event, round: 1);
  });

  testWidgets('bracket: stations stay by the names after each score', (
    tester,
  ) async {
    Map<String, dynamic> side(String uid) => <String, dynamic>{
      'uid': uid,
      'displayName': uid,
      'sequences': <int>[],
      'puttsPerSequence': <int>[],
      'score': 0,
      'members': <Map<String, dynamic>>[],
    };
    final _Event event = newEvent(EventType.bracket)
      ..matchesPerRound = <int, List<CornholeMatch>>{
        0: <CornholeMatch>[
          CornholeMatch(
            id: 'm-A01',
            player1: side('Ada'),
            player2: side('Bo'),
            finished: false,
            started: true,
          ),
        ],
      }
      ..preparePlayerRegisterScoreContext();
    await open(tester, event);
    expect(find.textContaining('S6 · '), findsNWidgets(2));
    for (int i = 0; i < 2; i++) {
      final dynamic scores = tester.state(find.byType(RegisterScoreScores));
      event.activePlayerIndex = i;
      await scores.setScore(3);
      event.scoreSaved();
      await tester.pumpAndSettle();
      expect(find.textContaining('S6 · '), findsNWidgets(2));
    }
    // Three made each: both putt from S4 next.
    tester.widget<PageView>(find.byType(PageView)).controller!.jumpToPage(1);
    await tester.pumpAndSettle();
    expect(find.textContaining('S4 · '), findsNWidgets(2));
  });
}
