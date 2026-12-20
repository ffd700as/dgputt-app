import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/round.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/league/views/event/components/stations_editor.dart';
import 'package:dgputt/screens/league/views/event/views/register_score/register_score_view.dart';
import 'package:dgputt/theme/theme.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:dgputt/screens/league/views/event/views/register_score/components/station_infographic.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const StationDef _s1 = StationDef(key: 'S1', putts: 2, distanceIndex: 1);
const StationDef _s2 = StationDef(key: 'S2', putts: 2, distanceIndex: 2);

FormatConfig _format(List<StationDef> stations) =>
    FormatConfig.starter().copyWith(stations: stations);

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
  });

  group('editor', () {
    Future<List<FormatConfig>> pump(
      WidgetTester tester, {
      required List<StationDef> stations,
      bool locked = false,
    }) async {
      final List<FormatConfig> emitted = <FormatConfig>[];
      await tester.pumpWidget(
        ChangeNotifierProvider<SettingsProvider>(
          create: (_) => SettingsProvider(),
          child: MaterialApp(
            theme: theme(tester.view),
            home: Scaffold(
              body: SingleChildScrollView(
                child: StationsEditor(
                  initialConfig: _format(stations),
                  structureLocked: locked,
                  meterDistances: const ['4m', '5m', '6m'],
                  feetDistances: const ['13ft', '16ft', '20ft'],
                  availableTags: const [],
                  existingNames: const {},
                  onChanged: emitted.add,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.ensureVisible(find.text('Station 1'));
      await tester.tap(find.text('Station 1'));
      await tester.pumpAndSettle();
      return emitted;
    }

    final Finder field = find.byKey(const ValueKey('station_description_0'));

    testWidgets('saves what the admin types and keeps the cursor', (
      tester,
    ) async {
      final emitted = await pump(tester, stations: const [_s1, _s2]);
      await tester.ensureVisible(field);
      await tester.showKeyboard(field);
      // A trailing space, as between two words.
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'Kneel ',
          selection: TextSelection.collapsed(offset: 6),
        ),
      );
      await tester.pump();
      expect(emitted.last.stations.first.description, 'Kneel');
      expect(emitted.last.stations.last.description, isNull);
      final controller = tester.widget<TextField>(field).controller!;
      expect(controller.text, 'Kneel ');
      expect(controller.selection.baseOffset, 6);
    });

    testWidgets('is read-only when locked', (tester) async {
      await pump(
        tester,
        stations: [_s1.withDescription('Kneel down')],
        locked: true,
      );
      expect(field, findsNothing);
      expect(find.text('Kneel down'), findsOneWidget);
    });
  });

  group('score entry', () {
    Future<void> open(
      WidgetTester tester,
      FormatConfig cfg, {
      double width = 450,
      List<int>? alHits,
    }) async {
      tester.view.physicalSize = Size(width, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final int n = cfg.stations.length;
      LeaguePlayer player(String uid, List<int> hits, List<int> putts) =>
          LeaguePlayer(
            uid: uid,
            displayName: uid,
            checkedIn: true,
            checkedOut: false,
            rounds: <Round>[
              Round(
                group: 1,
                finished: false,
                putts: 0,
                hits: 0,
                puttsPerSequence: putts,
                hitsPerSequence: hits,
                puttsPerDst: List<int>.filled(12, 0),
                hitsPerDst: List<int>.filled(12, 0),
              ),
            ],
          );
      final List<LeaguePlayer> players = [
        player('Bo', List<int>.filled(n, 0), List<int>.filled(n, 0)),
        // A second player whose first attempt is entered.
        if (alHits != null)
          player('Al', alHits, [
            cfg.stations.first.putts,
            ...List<int>.filled(n - 1, 0),
          ]),
      ];
      final event = LeagueEventProvider()
        ..uid = 'Bo'
        ..eventType = EventType.classic
        ..eventFormat = EventFormat.stations
        ..activeEvent = LeagueEvent(
          id: 'e',
          title: 'Stations',
          format: EventFormat.stations,
          formatConfig: cfg,
          allowsGrouping: true,
        )
        ..players = players
        ..checkedInPlayers = players
        ..rounds = 1
        ..currentRound = 1
        ..currentPlayerRound = 1
        ..registered = true
        ..checkedIn = true
        ..started = true
        ..ongoing = true;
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

    final Finder info = find.byIcon(Icons.info_outline);

    testWidgets('the info button follows the station on screen', (
      tester,
    ) async {
      await open(
        tester,
        _format([
          _s1.withDescription('Kneel down'),
          _s2.withDescription('Behind the tree'),
        ]),
        width: 375,
      );
      // In the top right corner, with the round title still readable.
      expect(tester.getTopRight(info).dx, greaterThan(340));
      expect(tester.getTopRight(info).dy, lessThan(40));
      expect(find.text('Round 1 | Group 1'), findsOneWidget);

      await tester.tap(info);
      await tester.pumpAndSettle();
      expect(find.text('Kneel down'), findsOneWidget);
      expect(find.text('Behind the tree'), findsNothing);
      await tester.tap(find.byIcon(Icons.close_outlined));
      await tester.pumpAndSettle();

      tester
          .widget<PageView>(find.byType(PageView).first)
          .controller!
          .jumpToPage(1);
      await tester.pumpAndSettle();
      await tester.tap(info);
      await tester.pumpAndSettle();
      expect(find.text('Behind the tree'), findsOneWidget);
      expect(find.text('Kneel down'), findsNothing);
    });

    testWidgets('guides to a station without a description too', (
      tester,
    ) async {
      await open(tester, _format([_s1, _s2]));
      await tester.tap(info);
      await tester.pumpAndSettle();
      expect(find.byType(StationInfographic), findsOneWidget);
      expect(find.text('Max'), findsOneWidget);
      expect(find.text('How the round works'), findsOneWidget);
    });

    testWidgets('says when the station has escalating points', (tester) async {
      const String esc = 'Each make scores more than the one before.';
      await open(tester, _format([_s1, _s2]));
      await tester.tap(info);
      await tester.pumpAndSettle();
      expect(find.textContaining(esc), findsNothing);
      await tester.tap(find.byIcon(Icons.close_outlined));
      await tester.pumpAndSettle();

      await open(
        tester,
        _format([
          _s1.copyWith(
            points: const StationPointsRules(
              scoring: StationScoring.escalating,
            ),
          ),
          _s2,
        ]),
      );
      await tester.tap(info);
      await tester.pumpAndSettle();
      expect(find.textContaining(esc), findsOneWidget);
    });

    testWidgets('guides to the stations of the group\'s players only', (
      tester,
    ) async {
      await open(
        tester,
        _format([
          _s1.withDescription('Kneel down'),
          _s2.withDescription('Behind the tree'),
        ]).copyWith(roundEnd: RoundEnd.gauntlet),
        // Al made both putts of the first attempt: on to S2.
        alHits: [2, 0],
      );
      // First attempt: everyone at S1.
      await tester.tap(info);
      await tester.pumpAndSettle();
      expect(find.text('Kneel down'), findsOneWidget);
      expect(find.text('Behind the tree'), findsNothing);
      // The sign is on the first drawing only.
      expect(find.text('Reach S2'), findsOneWidget);
      expect(find.textContaining('on to S2'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close_outlined));
      await tester.pumpAndSettle();

      // Second attempt: Bo still at S1, Al at S2.
      tester
          .widget<PageView>(find.byType(PageView).first)
          .controller!
          .jumpToPage(1);
      await tester.pumpAndSettle();
      await tester.tap(info);
      await tester.pumpAndSettle();
      expect(find.text('Kneel down'), findsOneWidget);
      expect(find.text('Reach S2'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Behind the tree'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Behind the tree'), findsOneWidget);
    });
  });
}
