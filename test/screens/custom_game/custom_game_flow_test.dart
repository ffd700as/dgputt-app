import 'package:dgputt/components/games/scoresheet.dart';
import 'package:dgputt/components/games/summary/summary_box_strip.dart';
import 'package:dgputt/components/games/score_buttons.dart';
import 'package:dgputt/models/custom_game.dart';
import 'package:dgputt/models/custom_game_color.dart';
import 'package:dgputt/models/custom_game_icon.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/own_game_way.dart';
import 'package:dgputt/providers/custom_games_provider.dart';
import 'package:dgputt/providers/home_screen_provider.dart';
import 'package:dgputt/providers/practice_home_provider.dart';
import 'package:dgputt/providers/profile_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/providers/tag_provider.dart';
import 'package:dgputt/screens/custom_game/edit_game_screen.dart';
import 'package:dgputt/screens/custom_game/play_game_screen.dart';
import 'package:dgputt/screens/custom_game/widgets/setup_fields.dart';
import 'package:dgputt/screens/custom_game/widgets/station_setup_list.dart';
import 'package:dgputt/screens/putt/components/add_tile.dart';
import 'package:dgputt/screens/putt/components/practice_home_view.dart';
import 'package:dgputt/screens/putt/components/practice_menu.dart';
import 'package:dgputt/services/custom_game/custom_game_service.dart';
import 'package:dgputt/theme/theme.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:dgputt/components/games/game_data_cards.dart';
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/services.dart'
    show FontLoader, SystemChannels, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_firebase_auth.dart';
import '../../helpers/fake_practice_home.dart';

class _Games extends Fake implements CustomGameService {
  final Map<String, CustomGame> stored = {};
  bool offline = false;

  @override
  Future<List<CustomGame>> load(String uid) async {
    if (offline) throw StateError('offline');
    return stored.values.toList();
  }

  @override
  Future<CustomGame> save(String uid, CustomGame game) async {
    if (offline) throw StateError('offline');
    final id = game.id ?? 'g${stored.length + 1}';
    return stored[id] = game.copyWith(id: id);
  }

  @override
  Future<void> delete(String uid, String id) async {
    if (offline) throw StateError('offline');
    stored.remove(id);
  }
}

class _Profile extends ChangeNotifier implements ProfileProvider {
  @override
  String? get country => 'Norway';

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
    signInAs('Ada');
    // The test font is wider than any real one.
    for (final weight in ['regular', '500', '600', '700', '800']) {
      await (FontLoader(
        'Inter_$weight',
      )..addFont(rootBundle.load('assets/fonts/Roboto-Regular.ttf'))).load();
    }
    // The score buttons wait for the phone to vibrate.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
  });

  late _Games games;
  setUp(() => games = _Games());

  Future<void> pump(WidgetTester tester, Widget home) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => SettingsProvider()),
          ChangeNotifierProvider(create: (_) => TagProvider()),
          ChangeNotifierProvider<ProfileProvider>(create: (_) => _Profile()),
          ChangeNotifierProvider(create: (_) => HomeScreenProvider()),
          ChangeNotifierProvider(
            create: (_) => CustomGamesProvider(service: games),
          ),
          ChangeNotifierProvider(
            create: (_) => PracticeHomeProvider(
              service: FakePracticeHomeService(),
              shortcutService: FakeHomeShortcutService(),
            ),
          ),
        ],
        child: MaterialApp(
          theme: buildAppTheme(Brightness.light, tester.view),
          home: home,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Widget page({bool locked = false}) => Scaffold(
    appBar: AppBar(
      actions: [PracticeMenuButton(showAdmin: false, fullAccess: !locked)],
    ),
    body: PracticeHomeView(fullAccess: !locked, onShortcut: (_) {}),
  );

  Future<void> tapText(WidgetTester tester, String text) async {
    // A field being typed in scrolls itself back into view.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  final nameField = find.widgetWithText(TextField, 'Name');

  /// Types the name of the game, wherever the page is scrolled to.
  Future<void> enterName(WidgetTester tester, String name) async {
    await tester.ensureVisible(nameField);
    await tester.pumpAndSettle();
    await tester.enterText(nameField, name);
    await tester.pumpAndSettle();
  }

  /// Opens the options of the way to play (0) or the name (last).
  Future<void> openOptions(WidgetTester tester, {bool ofName = false}) async {
    final line = find.text('More options');
    final at = ofName ? line.last : line.first;
    await tester.ensureVisible(at);
    await tester.pumpAndSettle();
    await tester.tap(at);
    await tester.pumpAndSettle();
  }

  /// Presses the button that raises or lowers [setting].
  Future<void> step(
    WidgetTester tester,
    String setting, {
    int times = 1,
    bool down = false,
  }) async {
    final button = find.byTooltip(
      '${down ? 'Decrease' : 'Increase'} ${setting.toLowerCase()}',
    );
    for (int i = 0; i < times; i++) {
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
    }
  }

  Future<void> chooseWay(WidgetTester tester, OwnGameWay way) async {
    if (find.text('Change').evaluate().isNotEmpty) {
      await tapText(tester, 'Change');
    }
    await tapText(tester, way.label);
  }

  Finder numberField(String label) => find.descendant(
    of: find.widgetWithText(SetupNumber, label),
    matching: find.byType(TextField),
  );

  Future<void> tapStation(WidgetTester tester, int index) async {
    final row = find.byType(StationSetupRow).at(index);
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getTopLeft(row) + const Offset(80, 24));
    await tester.pumpAndSettle();
  }

  Future<void> create(WidgetTester tester) async {
    await tapText(tester, 'All games');
    await tapText(tester, 'Create game');
  }

  CustomGame game({int weight = 1, int putts = 5}) => CustomGame(
    id: 'g1',
    config: CustomGame.draft().config.copyWith(
      name: 'Garage ladder',
      stations: [
        StationDef(key: 'S1', distanceIndex: 1, putts: putts),
        StationDef(key: 'S2', distanceIndex: 3, putts: putts, weight: weight),
      ],
    ),
  );

  /// Number and caption of the avg (0) or PB (1) card.
  (String, String) card(WidgetTester tester, int index) {
    final widget = tester.widget<GameDataCard>(
      find.byType(GameDataCard).at(index),
    );
    return (widget.text ?? widget.data!, widget.subtitle!);
  }

  Future<void> score(WidgetTester tester, String label) async {
    await tester.tap(find.widgetWithText(ScoreButton, label));
    await tester.pumpAndSettle();
  }

  Future<void> ownGameMenu(WidgetTester tester, String action) async {
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is Tooltip && (w.message ?? '').startsWith('Edit or delete'),
      ),
    );
    await tester.pumpAndSettle();
    await tapText(tester, action);
  }

  testWidgets('a game is edited and deleted from All games', (tester) async {
    games.stored['g1'] = game();
    await pump(tester, page());
    await tapText(tester, 'All games');
    await ownGameMenu(tester, 'Edit game');
    await enterName(tester, 'Shed ladder');
    await tapText(tester, 'Save game');
    expect(games.stored['g1']!.name, 'Shed ladder');
    expect(find.text('shed ladder'), findsWidgets);

    await ownGameMenu(tester, 'Delete game');
    await tapText(tester, 'Cancel');
    expect(games.stored, hasLength(1));

    games.offline = true;
    await ownGameMenu(tester, 'Delete game');
    await tapText(tester, 'Delete');
    expect(find.text('Not deleted'), findsOneWidget);
    await tapText(tester, 'OK');
    expect(games.stored, hasLength(1));

    games.offline = false;
    await ownGameMenu(tester, 'Delete game');
    await tapText(tester, 'Delete');
    expect(games.stored, isEmpty);
    expect(find.text('shed ladder'), findsNothing);
  });

  testWidgets('a game is deleted from Edit practice', (tester) async {
    games.stored['g1'] = game();
    await pump(tester, page());
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tapText(tester, 'Edit screen');
    await tester.ensureVisible(find.byTooltip('Edit Garage ladder'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit Garage ladder'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Delete game'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tapText(tester, 'Delete game');
    await tapText(tester, 'Delete');
    expect(games.stored, isEmpty);
    expect(find.text('Edit screen'), findsOneWidget);
    expect(find.text('garage ladder'), findsNothing);
  });

  testWidgets('a game needs a name before it is saved', (tester) async {
    await pump(tester, page());
    await create(tester);
    await tapText(tester, 'Save game');
    expect(find.text('Give the game a name'), findsOneWidget);
    expect(games.stored, isEmpty);
  });

  testWidgets('a new game shows up on the practice page', (tester) async {
    await pump(tester, page());
    await create(tester);
    await enterName(tester, 'Garage ladder');
    await tapText(tester, 'Add station');
    await tapText(tester, 'Save game');
    expect(games.stored.values.single.config.stations, hasLength(2));
    expect(games.stored.values.single.config.savesToStats, isTrue);
    expect(find.text('garage ladder'), findsOneWidget);
  });

  testWidgets('keeps the chosen icon and statistics choice', (tester) async {
    await pump(tester, page());
    await create(tester);
    await enterName(tester, 'Garage ladder');
    await tester.ensureVisible(find.byTooltip('Change icon and colour'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Change icon and colour'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byTooltip('trophy'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(find.byTooltip('trophy'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('trophy'));
    await tester.pumpAndSettle();
    expect(find.text('Colour and icon'), findsNothing);
    await openOptions(tester, ofName: true);
    await tapText(tester, 'Count in Progress totals');
    await tapText(tester, 'Save game');
    expect(games.stored.values.single.icon, CustomGameIcon.trophy);
    expect(games.stored.values.single.countInTotals, isFalse);
    expect(find.byIcon(Icons.emoji_events), findsOneWidget);
  });

  testWidgets('keeps the chosen colour', (tester) async {
    await pump(tester, page());
    await create(tester);
    await enterName(tester, 'Garage ladder');
    await tester.ensureVisible(find.byTooltip('Change icon and colour'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Change icon and colour'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Purple'));
    await tester.pumpAndSettle();
    // Stays open, so the icon can be chosen too.
    expect(find.text('Colour and icon'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Save game');
    expect(games.stored.values.single.color, CustomGameColor.purple);
  });

  testWidgets('Survival with one life has no putting choice', (tester) async {
    games.stored['g1'] = game().copyWith(
      config: game().config.copyWith(
        roundEnd: RoundEnd.survival,
        survivalLives: 2,
        survivalPutting: SurvivalPutting.losePutts,
        stations: [game(putts: 2).config.stations.first],
      ),
    );
    await pump(tester, EditGameScreen(game: games.stored['g1']));
    await openOptions(tester);
    expect(find.text('At each station'), findsOneWidget);
    await step(tester, 'Lives', down: true);
    expect(find.text('At each station'), findsNothing);
    await tapText(tester, 'Save game');
    expect(games.stored['g1']!.config.lives, 1);
    expect(games.stored['g1']!.config.survivalPutting, SurvivalPutting.makeAll);
  });

  testWidgets('Score has no more options', (tester) async {
    final g = game();
    await pump(
      tester,
      EditGameScreen(
        game: g.copyWith(config: g.config.copyWith(scoreTiesOnTime: true)),
      ),
    );
    // Only those of the name.
    expect(find.text('More options'), findsOneWidget);
    expect(find.textContaining('clock'), findsNothing);
  });

  testWidgets('a description is saved and shown with the rules', (
    tester,
  ) async {
    games.stored['g1'] = game();
    await pump(tester, EditGameScreen(game: game()));
    await openOptions(tester, ofName: true);
    final field = find.widgetWithText(TextField, 'Description (optional)');
    await tester.ensureVisible(field);
    await tester.enterText(field, ' Warm-up before league night. ');
    await tester.pumpAndSettle();
    expect(find.textContaining('Description added'), findsOneWidget);
    await tapText(tester, 'Save game');
    final saved = games.stored['g1']!;
    expect(saved.description, 'Warm-up before league night.');

    await tester.pumpWidget(const SizedBox());
    await pump(tester, PlayGameScreen(game: saved));
    await tester.tap(find.byTooltip('How to play'));
    await tester.pumpAndSettle();
    expect(find.text('Warm-up before league night.'), findsOneWidget);
    expect(find.text('Play every station once, in order.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('laps are typed, saved and played', (tester) async {
    await pump(tester, EditGameScreen(game: game()));
    final field = numberField('Laps');
    await tester.ensureVisible(field);
    await tester.enterText(field, '');
    await tester.pumpAndSettle();
    expect(find.text('Enter 1 or more laps.'), findsOneWidget);
    await tapText(tester, 'Save game');
    expect(games.stored, isEmpty);
    await tester.ensureVisible(field);
    await tester.enterText(field, '2');
    await tester.pumpAndSettle();
    await step(tester, 'Laps');
    expect(find.text('Enter 1 or more laps.'), findsNothing);
    expect(
      find.textContaining('through all the stations 3 times'),
      findsOneWidget,
    );
    expect(find.text('10 putts per lap'), findsOneWidget);
    expect(find.textContaining('Best possible: 30'), findsOneWidget);
    await tapText(tester, 'Save game');
    final saved = games.stored['g1']!;
    expect((saved.config.rounds, saved.config.stations.length), (3, 2));

    await tester.pumpWidget(const SizedBox());
    await pump(tester, PlayGameScreen(game: saved));
    expect(find.text('points of 30'), findsOneWidget);
    expect(find.text('Lap 1 of 3'), findsOneWidget);
    await score(tester, '4');
    await score(tester, '4');
    expect(find.text('Lap 2 of 3'), findsOneWidget);
    expect(find.text('20 putts left'), findsOneWidget);
    expect(find.byType(ScoresheetCell), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('only Score and Time have a number of laps', (tester) async {
    final field = find.widgetWithText(SetupNumber, 'Laps');
    Future<void> check(
      FormatConfig Function(FormatConfig) rules,
      Matcher shown,
    ) async {
      final g = game();
      await tester.pumpWidget(const SizedBox());
      await pump(
        tester,
        EditGameScreen(game: g.copyWith(config: rules(g.config))),
      );
      expect(field, shown);
    }

    await check((c) => c, findsOneWidget);
    await check((c) => c.copyWith(roundEnd: RoundEnd.time), findsOneWidget);
    await check((c) => c.copyWith(timeLimitSeconds: 60), findsNothing);
    await check(
      (c) => c.copyWith(stationOrder: StationOrder.byMakes),
      findsNothing,
    );
    for (final end in [
      RoundEnd.targetScore,
      RoundEnd.survival,
      RoundEnd.gauntlet,
    ]) {
      await check((c) => c.copyWith(roundEnd: end), findsNothing);
    }
  });

  testWidgets('a distance can be chosen before the station', (tester) async {
    games.stored['g1'] = game();
    await pump(tester, EditGameScreen(game: game()));
    final labels = SettingsProvider().dst;
    await tapStation(tester, 0);
    await tapText(tester, 'Select per station');
    expect(find.textContaining('You choose the distance'), findsOneWidget);
    await tapText(tester, 'Save game');
    final saved = games.stored['g1']!;
    expect(
      [for (final s in saved.config.stations) s.choosesDistance],
      [true, false],
    );

    await tester.pumpWidget(const SizedBox());
    await pump(tester, PlayGameScreen(game: saved));
    expect(find.text('Choose distance'), findsOneWidget);
    expect(find.byType(ScoreButton), findsNothing);
    expect(find.text('Go back'), findsNothing);
    await tester.tap(find.text(labels[6]));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Choose distance'), findsNothing);
    expect(find.text(labels[6]), findsWidgets);
    await score(tester, '4');
    expect(find.text('Choose distance'), findsNothing);
    await score(tester, '4');
    expect(find.text('Save & Finish'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a station can have a random distance', (tester) async {
    games.stored['g1'] = game();
    await pump(tester, EditGameScreen(game: game()));
    await tapStation(tester, 0);
    final labels = SettingsProvider().dst;
    expect(find.text('Min distance'), findsNothing);
    await tapText(tester, 'Random');
    expect(find.text('Random ${labels[1]} to ${labels[4]}'), findsOneWidget);
    // A min past the max takes the max along.
    await step(tester, 'Min distance', times: 5);
    expect(find.text('Random ${labels[6]} to ${labels[6]}'), findsOneWidget);
    await step(tester, 'Max distance', times: 2);
    await tapText(tester, 'Add station');
    await tapText(tester, 'Save game');
    final saved = games.stored['g1']!.config.stations;
    expect((saved[0].distanceIndex, saved[0].maxDistanceIndex), (6, 8));
    expect(saved[1].isRandom, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('two games cannot have the same name', (tester) async {
    games.stored['g1'] = game();
    await pump(tester, page());
    await create(tester);
    await enterName(tester, 'garage LADDER');
    await tapText(tester, 'Save game');
    expect(find.text('You already have a game with this name'), findsOneWidget);
    expect(games.stored, hasLength(1));
  });

  testWidgets('stays on the game when saving fails', (tester) async {
    await pump(tester, page());
    await create(tester);
    await enterName(tester, 'Garage ladder');
    games.offline = true;
    await tapText(tester, 'Save game');
    expect(find.byType(EditGameScreen), findsOneWidget);
    expect(find.text('Not saved'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('without a subscription, nothing can be created', (tester) async {
    await pump(tester, page(locked: true));
    final tile = tester.widget<AddTile>(find.byType(AddTile));
    expect(tile.label, 'create game');
    expect(tile.locked, isTrue);
    expect(find.byIcon(Icons.add), findsNothing);
  });

  testWidgets('plays every station and adds up the points', (tester) async {
    await pump(tester, PlayGameScreen(game: game(weight: 2)));
    expect(find.textContaining('Station'), findsNothing);
    expect(tester.widget<AppBar>(find.byType(AppBar)).backgroundColor!.a, 1);
    await tester.tap(find.widgetWithText(ScoreButton, '3'));
    await tester.pumpAndSettle();
    expect(find.text('points of 15'), findsOneWidget);
    expect(find.text('5 putts left'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.backspace));
    await tester.pumpAndSettle();
    expect(find.text('10 putts left'), findsOneWidget);
    await tester.tap(find.widgetWithText(ScoreButton, '3'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ScoreButton, '5'));
    await tester.pumpAndSettle();
    expect(find.text('Save & Finish'), findsOneWidget);
    expect(find.textContaining('13'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a new station continues the stations so far', (tester) async {
    final g = game();
    await pump(tester, EditGameScreen(game: g));
    for (int i = 0; i < 2; i++) {
      await tapText(tester, 'Add station');
    }
    expect(find.text('20 putts'), findsOneWidget);
    await tester.ensureVisible(find.byTooltip('Remove station 2'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Remove station 2'));
    await tester.pumpAndSettle();
    expect(find.text('15 putts'), findsOneWidget);
    await tapText(tester, 'Save game');
    final stations = games.stored.values.single.config.stations;
    // 1, 3 is continued with 5 and 7, and then 3 is removed.
    expect(stations.map((s) => s.distanceIndex), [1, 5, 7]);
    expect(stations.map((s) => s.key), ['S1', 'S2', 'S3']);
  });

  testWidgets('stations are dragged into another order', (tester) async {
    await pump(tester, EditGameScreen(game: game(weight: 2)));
    await tester.ensureVisible(find.byType(StationSetupRow).last);
    await tester.pumpAndSettle();
    final handles = find.byIcon(Icons.drag_indicator);
    final drag = await tester.startGesture(tester.getCenter(handles.first));
    await tester.pump(const Duration(milliseconds: 100));
    for (int i = 0; i < 4; i++) {
      await drag.moveBy(const Offset(0, 18));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await drag.up();
    await tester.pumpAndSettle();
    // The points followed the station they belong to.
    expect(
      tester
          .widget<StationSetupRow>(find.byType(StationSetupRow).first)
          .details,
      '5 putts, 2 per hit',
    );
    await tapText(tester, 'Save game');
    final stations = games.stored.values.single.config.stations;
    expect(stations.map((s) => s.distanceIndex), [3, 1]);
    expect(stations.map((s) => s.weight), [2, 1]);
    expect(stations.map((s) => s.key), ['S1', 'S2']);
  });

  testWidgets('one station is open at a time', (tester) async {
    await pump(tester, EditGameScreen(game: game()));
    expect(find.text('Set distance'), findsNothing);
    await tapStation(tester, 0);
    expect(find.text('Set distance'), findsOneWidget);
    await tapStation(tester, 1);
    expect(find.text('Set distance'), findsOneWidget);
    await tapStation(tester, 1);
    expect(find.text('Set distance'), findsNothing);
  });

  testWidgets('station lines fit a narrow phone with large text', (
    tester,
  ) async {
    final g = game();
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pump(
      tester,
      EditGameScreen(
        game: g.copyWith(
          config: g.config.copyWith(
            stations: [
              g.config.stations.first.copyWith(maxDistanceIndex: 9),
              g.config.stations.last.copyWith(choosesDistance: true),
            ],
          ),
        ),
      ),
    );
    tester.view.physicalSize = const Size(960, 2000);
    await tester.pumpAndSettle();
    // The remove buttons are in line, however long the distance is.
    final removes = find.byIcon(Icons.close);
    expect(
      tester.getCenter(removes.first).dx,
      tester.getCenter(removes.last).dx,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the second station is a copy of the first', (tester) async {
    await pump(tester, page());
    await create(tester);
    await enterName(tester, 'Ladder');
    await tapText(tester, 'Add station');
    await tapText(tester, 'Save game');
    final stations = games.stored.values.single.config.stations;
    expect(stations.map((s) => s.distanceIndex), [1, 1]);
  });

  for (final way in OwnGameWay.values) {
    testWidgets('${way.label} can be chosen, saved and opened', (tester) async {
      await pump(tester, page());
      await create(tester);
      await chooseWay(tester, way);
      await enterName(tester, 'Mine');
      // Words that only make sense in an event.
      for (final word in ['player', 'group', 'event']) {
        expect(find.textContaining(word), findsNothing, reason: word);
      }
      await tapText(tester, 'Save game');
      final saved = games.stored.values.single.config;
      expect(OwnGameWay.of(saved), way);
      expect(saved.hasLapLimit, !way.hasMaxLaps);
      await tapText(tester, 'mine');
      expect(find.byType(PlayGameScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Target and Survival start without a lap limit', (tester) async {
    await pump(tester, EditGameScreen(game: game()));
    for (final way in [OwnGameWay.target, OwnGameWay.survival]) {
      await chooseWay(tester, OwnGameWay.score);
      await chooseWay(tester, way);
      expect(find.text('No limit'), findsOneWidget, reason: way.label);
    }
    // Laps the player picked stay when trying the other one.
    await step(tester, 'Max laps', times: 9, down: true);
    expect(find.textContaining('after 3 laps'), findsOneWidget);
    await chooseWay(tester, OwnGameWay.target);
    expect(find.textContaining('after 3 laps'), findsOneWidget);
  });

  testWidgets('a saved Target game keeps its lap limit', (tester) async {
    final g = game();
    await pump(
      tester,
      EditGameScreen(
        game: g.copyWith(
          config: g.config.copyWith(roundEnd: RoundEnd.targetScore, maxLaps: 3),
        ),
      ),
    );
    expect(find.textContaining('after 3 laps'), findsOneWidget);
  });

  testWidgets('a mistake is shown where it is', (tester) async {
    await pump(tester, EditGameScreen(game: game()));
    await chooseWay(tester, OwnGameWay.target);
    await step(tester, 'Max laps', times: 9, down: true);
    final field = numberField('Points to reach');
    await tester.ensureVisible(field);
    await tester.enterText(field, '900');
    await tester.pumpAndSettle();
    expect(find.textContaining('at most 30 points here'), findsOneWidget);
    // Saving from further down goes back up to it.
    await tester.ensureVisible(find.text('Delete game'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Save game');
    expect(games.stored, isEmpty);
    expect(field.hitTestable(), findsOneWidget);
    await tester.enterText(field, '');
    await tester.pumpAndSettle();
    expect(find.text('Enter the points to reach.'), findsOneWidget);
    await tester.enterText(field, '30');
    await tapText(tester, 'Save game');
    expect(games.stored.values.single.config.targetScore, 30);
  });

  testWidgets('a missing name is scrolled to', (tester) async {
    await pump(tester, page());
    await create(tester);
    await tapText(tester, 'Save game');
    expect(find.text('Give the game a name').hitTestable(), findsOneWidget);
    expect(nameField.hitTestable(), findsOneWidget);
  });

  testWidgets('bonuses are off or the points you pick', (tester) async {
    await pump(tester, EditGameScreen(game: game()));
    await tapStation(tester, 0);
    await tapText(tester, 'Points');
    await step(tester, 'Bonus, first putt made', times: 3);
    await step(tester, 'Bonus, last putt made', times: 10);
    await step(tester, 'Bonus, every putt made', times: 10);
    await step(tester, 'Points per hit');
    expect(find.text('5 putts, 2 per hit, 3 bonuses'), findsOneWidget);
    await step(tester, 'Bonus, last putt made', times: 10, down: true);
    await tapText(tester, 'Save game');
    final saved = games.stored.values.single.config.stations.first;
    expect(saved.weight, 2);
    expect(saved.points.firstBonus.extra, 3);
    expect(saved.points.lastBonus.extra, 0);
    expect(saved.points.allBonus.extra, 50);
  });

  testWidgets('points that grow have no bonuses', (tester) async {
    await pump(tester, EditGameScreen(game: game()));
    await tapStation(tester, 0);
    await tapText(tester, 'Points');
    await step(tester, 'Bonus, first putt made');
    await tapText(tester, 'More and more');
    expect(find.text('Bonus, first putt made'), findsNothing);
    await tester.enterText(numberField('Points per hit'), '');
    await tester.pumpAndSettle();
    expect(find.text('Enter the points per hit at station 1.'), findsOneWidget);
    await tester.enterText(numberField('Points per hit'), '4');
    await tapText(tester, 'Save game');
    final saved = games.stored.values.single.config.stations.first;
    expect(saved.weight, 4);
    expect(saved.points.scoring, StationScoring.escalating);
    expect(saved.points.firstBonus.enabled, isFalse);
  });

  testWidgets('a ladder is made from a min and a max distance', (tester) async {
    await pump(tester, EditGameScreen(game: game()));
    await chooseWay(tester, OwnGameWay.gauntlet);
    await tapText(tester, 'Ladder');
    expect(find.byType(StationSetupRow), findsNothing);
    // From 1 to 3, the distances the stations had.
    expect(find.textContaining('3 stations, one for every'), findsOneWidget);
    await step(tester, 'Min distance', down: true);
    await step(tester, 'Max distance', times: 2);
    await step(tester, 'Putts per attempt', times: 3, down: true);
    await step(tester, 'Makes to move on', down: true);
    await tapText(tester, 'Save game');
    final saved = games.stored.values.single.config;
    expect(saved.stations.map((s) => s.distanceIndex), [0, 1, 2, 3, 4, 5]);
    expect(saved.stations.map((s) => s.putts).toSet(), {2});
    expect(saved.gauntletMakesToAdvance, 1);
    expect(saved.gauntletLadder, isTrue);
  });

  testWidgets('trying another way keeps the stations', (tester) async {
    await pump(tester, EditGameScreen(game: game(weight: 2)));
    await chooseWay(tester, OwnGameWay.makes);
    expect(find.byType(StationSetupRow), findsNWidgets(6));
    await openOptions(tester);
    await tapText(tester, 'Long, 10m to 15m');
    await chooseWay(tester, OwnGameWay.gauntlet);
    await tapText(tester, 'Ladder');
    await chooseWay(tester, OwnGameWay.survival);
    await openOptions(tester);
    await tapText(tester, 'Increasing distance');
    expect(find.byType(StationSetupRow), findsOneWidget);
    await chooseWay(tester, OwnGameWay.score);
    await tapText(tester, 'Save game');
    expect(
      [
        for (final s in games.stored.values.single.config.stations)
          (s.distanceIndex, s.weight),
      ],
      [(1, 1), (3, 2)],
    );
  });

  testWidgets('lives can be a word', (tester) async {
    await pump(tester, EditGameScreen(game: game()));
    await chooseWay(tester, OwnGameWay.survival);
    await openOptions(tester);
    await tapText(tester, 'Lose missed putts');
    await tapText(tester, 'A word');
    final field = find.widgetWithText(TextField, 'Word');
    await tester.ensureVisible(field);
    await tester.enterText(field, '');
    await tester.pumpAndSettle();
    expect(find.text('Enter a word.'), findsOneWidget);
    await tester.enterText(field, 'putt');
    await tester.pumpAndSettle();
    expect(find.textContaining('spelled PUTT'), findsOneWidget);
    await tapText(tester, 'Save game');
    final saved = games.stored.values.single.config;
    expect((saved.horseWord, saved.lives), ('PUTT', 4));
    // One putt per life, on one station.
    expect(saved.survivalPutting, SurvivalPutting.losePutts);
    expect(saved.stations.map((s) => s.putts), [4]);
  });

  CustomGame withRules(FormatConfig Function(FormatConfig) change) {
    final g = game(putts: 3);
    return g.copyWith(config: change(g.config));
  }

  group('avg and PB cards count what decides the game', () {
    Future<void> check(
      WidgetTester tester,
      FormatConfig Function(FormatConfig) rules, {
      required List<int> scores,
      required (String, String) avg,
      required String now,
      required (String, String) pb,
      bool totals = true,
    }) async {
      await pump(
        tester,
        PlayGameScreen(
          game: withRules(rules).copyWith(countInTotals: totals),
          loadRounds: (key) async => [
            for (final s in scores)
              {
                'game': key,
                'score': s,
                'hits': 3,
                'putts': 6,
                'hitsPerDst': [3],
                'puttsPerDst': [6],
              },
          ],
        ),
      );
      if (find.byType(ScoreButton).evaluate().isNotEmpty) {
        await score(tester, '3');
      }
      expect(card(tester, 0), avg);
      expect(find.text(now), findsOneWidget);
      expect(card(tester, 1), pb);
      expect(find.text('50%'), findsNWidgets(scores.isEmpty ? 0 : 2));
      expect(tester.takeException(), isNull);
    }

    testWidgets(
      'score: points, most is best',
      (tester) => check(
        tester,
        (c) => c,
        scores: [2, 5],
        avg: ('3.5', 'avg'),
        now: 'points of 6',
        pb: ('5', 'pb'),
        totals: false,
      ),
    );

    testWidgets(
      'target: stations, fewest is best',
      (tester) => check(
        tester,
        (c) => c.copyWith(roundEnd: RoundEnd.targetScore, targetScore: 20),
        scores: [9, 7],
        avg: ('8.0', 'avg'),
        now: 'points to go',
        pb: ('7', 'pb'),
      ),
    );

    testWidgets(
      'survival: stations, most is best',
      (tester) => check(
        tester,
        (c) => c.copyWith(
          roundEnd: RoundEnd.survival,
          survivalPutting: SurvivalPutting.fixedPutts,
        ),
        scores: [9, 7],
        avg: ('8.0', 'avg'),
        now: 'station played',
        pb: ('9', 'pb'),
      ),
    );

    testWidgets(
      'gauntlet: putts, fewest is best',
      (tester) => check(
        tester,
        (c) => c.copyWith(roundEnd: RoundEnd.gauntlet),
        scores: [12, 9],
        avg: ('10.5', 'avg'),
        now: 'putts used',
        pb: ('9', 'pb'),
      ),
    );

    testWidgets(
      'time: lowest is best',
      (tester) => check(
        tester,
        (c) => c.copyWith(roundEnd: RoundEnd.time),
        scores: [75, 90],
        avg: ('1:23', 'avg'),
        now: 'total time',
        pb: ('1:15', 'pb'),
      ),
    );

    testWidgets(
      'nothing to show before the first round',
      (tester) => check(
        tester,
        (c) => c,
        scores: [],
        avg: ('-', 'avg'),
        now: 'points of 6',
        pb: ('-', 'pb'),
      ),
    );
  });

  testWidgets('a best is celebrated for a game not in the totals', (
    tester,
  ) async {
    await pump(
      tester,
      PlayGameScreen(
        game: game().copyWith(countInTotals: false),
        loadRounds: (key) async => [
          {'game': key, 'score': 4, 'hits': 4, 'putts': 10},
        ],
      ),
    );
    await score(tester, '4');
    await score(tester, '4');
    expect(find.text('PERSONAL BEST'), findsOneWidget);
  });

  testWidgets('target score counts down to the target', (tester) async {
    await pump(
      tester,
      PlayGameScreen(
        game: withRules(
          (c) => c.copyWith(
            roundEnd: RoundEnd.targetScore,
            targetScore: 7,
            targetExact: true,
          ),
        ),
      ),
    );
    await score(tester, '3');
    await score(tester, '3');
    expect(find.text('points to go'), findsOneWidget);
    expect(find.text('1 putt from '), findsOneWidget);
    await score(tester, 'Hit');
    expect(find.textContaining('stations to reach 7'), findsOneWidget);
    expect(find.byType(SummaryBoxStrip), findsOneWidget);
    expect(find.text('Save & Finish'), findsOneWidget);
  });

  testWidgets('survival shows what a miss costs', (tester) async {
    await pump(
      tester,
      PlayGameScreen(
        game: withRules(
          (c) => c.copyWith(
            roundEnd: RoundEnd.survival,
            survivalLivesStyle: SurvivalLivesStyle.count,
            survivalLives: 3,
            survivalPutting: SurvivalPutting.fixedPutts,
          ),
        ),
      ),
    );
    expect(find.byIcon(Icons.favorite), findsNWidgets(3));
    expect(find.text('Out'), findsOneWidget);
    expect(find.text('-1 life'), findsOneWidget);
    await score(tester, '2');
    expect(find.byIcon(Icons.heart_broken), findsOneWidget);
    await score(tester, '1');
    expect(find.textContaining('stations played'), findsOneWidget);
    expect(find.byType(SummaryBoxStrip), findsNothing);
  });

  testWidgets('survival until all are in asks for misses', (tester) async {
    await pump(
      tester,
      PlayGameScreen(
        game: withRules(
          (c) => c.copyWith(
            roundEnd: RoundEnd.survival,
            survivalLivesStyle: SurvivalLivesStyle.word,
            horseWord: 'ACE',
            survivalPutting: SurvivalPutting.makeAll,
          ),
        ),
      ),
    );
    expect(find.text('Misses before they were all in'), findsOneWidget);
    await score(tester, '1');
    await score(tester, '2 · Out');
    expect(find.text('Putts made before the last miss'), findsOneWidget);
    await score(tester, '2');
    expect(find.text('Save & Finish'), findsOneWidget);
  });

  testWidgets('gauntlet says where a score leads', (tester) async {
    await pump(
      tester,
      PlayGameScreen(
        game: withRules(
          (c) => c.copyWith(
            roundEnd: RoundEnd.gauntlet,
            gauntletRoute: GauntletRoute.oneWay,
          ),
        ),
      ),
    );
    expect(find.text('To station 2'), findsOneWidget);
    await score(tester, '3');
    expect(find.text('Finish'), findsOneWidget);
    expect(find.text('To station 1'), findsOneWidget);
    await score(tester, '3');
    expect(find.textContaining('putts to finish'), findsOneWidget);
  });

  testWidgets('time needs the clock started and stopped', (tester) async {
    await pump(
      tester,
      PlayGameScreen(
        game: withRules(
          (c) => c.copyWith(
            roundEnd: RoundEnd.time,
            timeMode: TimeMode.perStation,
          ),
        ),
      ),
    );
    for (int i = 0; i < 2; i++) {
      await tester.tap(find.text('Start'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Stop'));
      await tester.pump(const Duration(seconds: 1));
      expect(find.textContaining(RegExp(r'^\+\d+ s$')), findsWidgets);
      await score(tester, '3');
    }
    expect(find.text('Save & Finish'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bonus putts are marked before the hits', (tester) async {
    await pump(
      tester,
      PlayGameScreen(
        game: withRules(
          (c) => c.copyWith(
            stations: [
              c.stations.first.copyWith(
                points: const StationPointsRules(
                  firstBonus: StationBonus(enabled: true, points: 4),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('Made\nfirst'));
    await tester.pumpAndSettle();
    await score(tester, '1');
    expect(find.textContaining('5/7', findRichText: true), findsOneWidget);
  });

  // Every option that changes a scoring screen, on a narrow phone with ten
  // putts, the most a station can have.
  final many = [
    for (int i = 0; i < 12; i++)
      StationDef(key: 'S${i + 1}', distanceIndex: i, putts: 10),
  ];
  final random = [
    for (final s in many) s.copyWith(distanceIndex: 0, maxDistanceIndex: 11),
  ];
  final chosen = [for (final s in many) s.copyWith(choosesDistance: true)];
  final Map<String, FormatConfig Function(FormatConfig)> variants = {
    'by makes': (c) => c.copyWith(
      stationOrder: StationOrder.byMakes,
      stations: many.sublist(0, 6).map((s) => s.copyWith(putts: 5)).toList(),
    ),
    'time limit': (c) => c.copyWith(timeLimitSeconds: 60),
    'timed score': (c) => c.copyWith(scoreTiesOnTime: true),
    'target': (c) => c.copyWith(
      roundEnd: RoundEnd.targetScore,
      targetExact: true,
      targetScore: 999,
    ),
    'word': (c) => c.copyWith(
      roundEnd: RoundEnd.survival,
      survivalLivesStyle: SurvivalLivesStyle.word,
      horseWord: 'WWWWWWWWWW',
    ),
    'ten lives': (c) => c.copyWith(
      roundEnd: RoundEnd.survival,
      survivalLivesStyle: SurvivalLivesStyle.count,
      survivalLives: 10,
    ),
    'lost putts, further out': (c) => c.copyWith(
      roundEnd: RoundEnd.survival,
      survivalLivesStyle: SurvivalLivesStyle.count,
      survivalLives: 10,
      survivalPutting: SurvivalPutting.losePutts,
      survivalIncreasing: true,
      stations: [many.last],
    ),
    'time': (c) => c.copyWith(roundEnd: RoundEnd.time),
    'rounds, score': (c) => c.copyWith(rounds: 99),
    'rounds, time': (c) => c.copyWith(roundEnd: RoundEnd.time, rounds: 99),
    'chosen, score': (c) => c.copyWith(stations: chosen),
    'chosen, gauntlet': (c) =>
        c.copyWith(roundEnd: RoundEnd.gauntlet, stations: chosen),
    'chosen, time': (c) =>
        c.copyWith(roundEnd: RoundEnd.time, stations: chosen),
    'random, score': (c) => c.copyWith(stations: random),
    'random, time': (c) =>
        c.copyWith(roundEnd: RoundEnd.time, stations: random),
    'random, by makes': (c) => c.copyWith(
      stationOrder: StationOrder.byMakes,
      stations: random.sublist(0, 6).map((s) => s.copyWith(putts: 5)).toList(),
    ),
    'random, gauntlet': (c) =>
        c.copyWith(roundEnd: RoundEnd.gauntlet, stations: random),
    'gauntlet': (c) => c.copyWith(
      roundEnd: RoundEnd.gauntlet,
      gauntletRoute: GauntletRoute.thereAndBack,
      gauntletAfterMiss: GauntletMiss.backToStart,
    ),
  };
  for (final MapEntry(key: name, value: rules) in variants.entries) {
    testWidgets('fits a narrow phone: $name', (tester) async {
      final g = game();
      final config = rules(g.config.copyWith(stations: many));
      expect(CustomGame.isPlayable(config), isTrue);
      await pump(tester, PlayGameScreen(game: g.copyWith(config: config)));
      tester.view.physicalSize = const Size(1080, 1920);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      if (find.text('Choose distance').evaluate().isNotEmpty) {
        await tester.ensureVisible(find.text(SettingsProvider().dst.last));
        await tester.tap(find.text(SettingsProvider().dst.last));
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      if (!config.isTimed) {
        await tester.tap(find.byType(ScoreButton).last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(const SizedBox());
      await pump(tester, EditGameScreen(game: g.copyWith(config: config)));
      tester.view.physicalSize = const Size(1080, 1920);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  for (final putts in [1, 2, 6, 10]) {
    testWidgets('has a button for every score with $putts putts', (
      tester,
    ) async {
      await pump(tester, PlayGameScreen(game: game(putts: putts)));
      for (int n = 0; n <= putts; n++) {
        final label = putts == 1 && n == 1 ? 'Hit' : '$n';
        expect(find.widgetWithText(ScoreButton, label), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
