import 'package:dgputt/components/game_listtile.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/models/custom_game.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/practice_home.dart';
import 'package:dgputt/providers/custom_games_provider.dart';
import 'package:dgputt/providers/home_screen_provider.dart';
import 'package:dgputt/providers/practice_home_provider.dart';
import 'package:dgputt/screens/putt/components/practice_home_view.dart';
import 'package:dgputt/screens/putt/components/practice_menu.dart';
import 'package:dgputt/screens/putt/components/shortcut_card.dart';
import 'package:dgputt/services/custom_game/custom_game_service.dart';
import 'package:dgputt/theme/theme.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/fake_firebase_auth.dart';
import '../../helpers/fake_practice_home.dart';

class _Games extends Fake implements CustomGameService {
  _Games(this.games);

  final List<CustomGame> games;

  @override
  Future<List<CustomGame>> load(String uid) async => games;
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    setupFirebaseCoreMocks();
    await Firebase.initializeApp();
    signInAs('Ada');
    // The test font is wider than any real one.
    for (final weight in ['regular', '500', '600', '700', '800']) {
      await (FontLoader(
        'Inter_$weight',
      )..addFont(rootBundle.load('assets/fonts/Roboto-Regular.ttf'))).load();
    }
  });

  final ladder = CustomGame.draft()
      .withName('Garage ladder')
      .copyWith(id: 'g1');
  late FakePracticeHomeService service;
  final opened = <HomeShortcut>[];

  setUp(opened.clear);

  Future<void> pump(
    WidgetTester tester, {
    PracticeHome? home,
    bool fullAccess = true,
    double width = 390,
  }) async {
    service = FakePracticeHomeService(remote: home);
    tester.view.physicalSize = Size(width, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => HomeScreenProvider()),
          ChangeNotifierProvider(
            create: (_) => CustomGamesProvider(service: _Games([ladder])),
          ),
          ChangeNotifierProvider(
            create: (_) => PracticeHomeProvider(
              service: service,
              shortcutService: FakeHomeShortcutService(),
            ),
          ),
        ],
        child: MaterialApp(
          theme: buildAppTheme(Brightness.light, tester.view),
          home: Scaffold(
            appBar: AppBar(
              actions: [
                PracticeMenuButton(showAdmin: false, fullAccess: fullAccess),
              ],
            ),
            body: PracticeHomeView(
              fullAccess: fullAccess,
              onShortcut: opened.add,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openEdit(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit screen'));
    await tester.pumpAndSettle();
  }

  List<String> tiles(WidgetTester tester) => [
    for (final t in tester.widgetList<GameListTile>(find.byType(GameListTile)))
      t.games[t.index].title.toLowerCase(),
  ];

  PracticeHome chosen(
    List<String> games, [
    List<HomeShortcut> shortcuts = const [],
  ]) => PracticeHome(games: games, shortcuts: shortcuts, updatedAt: 1);

  testWidgets('until it is changed, every game is there', (tester) async {
    await pump(tester);
    expect(tiles(tester), hasLength(14));
    expect(tiles(tester).first, 'stormputt');
    expect(tiles(tester).last, 'garage ladder');
    expect(find.byType(ShortcutCard), findsNothing);
    expect(find.text('Create your own'), findsOneWidget);
  });

  testWidgets('shows the chosen games in order, and how many are left', (
    tester,
  ) async {
    await pump(tester, home: chosen(['jyly', 'own:g1', 'own:gone', 'twenty']));
    expect(tiles(tester), ['jyly', 'garage ladder', 'twenty']);
    expect(find.text('11 more, or create your own'), findsOneWidget);
    expect(find.byIcon(Icons.person), findsOneWidget);
  });

  testWidgets('a free player keeps the free games and sees the rest locked', (
    tester,
  ) async {
    await pump(tester, fullAccess: false);
    expect(tiles(tester).take(5), [
      'stormputt',
      'twenty',
      'fifty',
      'jyly',
      'frøysa',
    ]);
    expect(find.text('More with full access'), findsOneWidget);
    // Seven built-in games, the own game and creating one.
    expect(find.byIcon(Icons.lock), findsNWidgets(9));
    expect(find.text('All games'), findsNothing);
  });

  testWidgets('shortcuts open what they show', (tester) async {
    await pump(
      tester,
      home: chosen(['jyly'], [HomeShortcut.nextEvent, HomeShortcut.c1]),
    );
    expect(find.text('68%'), findsNWidgets(2));
    await tester.tap(find.byType(ShortcutCard).last);
    expect(opened, [HomeShortcut.c1]);
  });

  testWidgets('without a subscription, paid shortcuts are left out', (
    tester,
  ) async {
    await pump(
      tester,
      fullAccess: false,
      home: chosen(['jyly'], [HomeShortcut.nextEvent, HomeShortcut.c1]),
    );
    expect(find.byType(ShortcutCard), findsOneWidget);
  });

  testWidgets('games can be removed and added again', (tester) async {
    await pump(tester, home: chosen(['jyly', 'own:gone', 'twenty']));
    await openEdit(tester);
    await tester.tap(find.byTooltip('Remove JYLY'));
    await tester.pumpAndSettle();
    // A game that can't be found now may only not be loaded.
    expect(service.remote!.games, ['own:gone', 'twenty']);

    await tester.tap(find.text('add game'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('garage ladder'));
    await tester.pumpAndSettle();
    expect(service.remote!.games, ['own:gone', 'twenty', 'own:g1']);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(tiles(tester), ['twenty', 'garage ladder']);
  });

  testWidgets('games can be dragged into another order', (tester) async {
    await pump(tester, home: chosen(['jyly', 'twenty', 'fifty', 'streak']));
    await openEdit(tester);
    final drag = await tester.startGesture(
      tester.getCenter(find.text('streak')),
    );
    await tester.pump(const Duration(milliseconds: 300));
    for (final over in ['fifty', 'jyly']) {
      await drag.moveTo(tester.getCenter(find.text(over)));
      await tester.pump();
      await tester.pump();
    }
    expect(service.remote!.games!.first, 'jyly', reason: 'not dropped yet');
    await drag.up();
    await tester.pumpAndSettle();
    expect(service.remote!.games, ['streak', 'jyly', 'twenty', 'fifty']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('All games can be filtered on win condition', (tester) async {
    await pump(tester, home: chosen([]));
    await tester.tap(find.text('All games'));
    await tester.pumpAndSettle();

    Future<void> choose(String condition) async {
      await tester.tap(find.byType(DropdownButtonFormField<RoundEnd?>));
      await tester.pumpAndSettle();
      await tester.tap(find.text(condition).last);
      await tester.pumpAndSettle();
    }

    Future<void> expectGames(String condition, List<String> games) async {
      await choose(condition);
      final shown = [
        for (final tile in tester.widgetList<ListTile>(
          find.descendant(
            of: find.byType(BottomSheet),
            matching: find.byType(ListTile),
          ),
        ))
          (tile.title! as AppText).text,
      ];
      expect(shown, games, reason: condition);
    }

    await expectGames('Score', [
      'garage ladder',
      'stormputt',
      'twenty',
      'fifty',
      'jyly',
      'frøysa',
      'shuffle',
      'aim',
      'putting lab',
    ]);
    await expectGames('Target score', ['hundred', 'cornhole']);
    await expectGames('Survival', ['survival', 'streak']);
    await expectGames('Gauntlet', ['runsjø']);
    await expectGames('Time', []);
    expect(find.textContaining('No games with this'), findsOneWidget);
    await choose('All');
    expect(find.text('garage ladder'), findsOneWidget);
  });

  testWidgets('no more than four shortcuts', (tester) async {
    await pump(tester, home: chosen(['jyly']));
    await openEdit(tester);
    await tester.tap(find.text('add shortcut'));
    await tester.pumpAndSettle();
    for (final s in HomeShortcut.values) {
      await tester.tap(find.text(s.description));
      await tester.pumpAndSettle();
    }
    expect(service.remote!.shortcuts, HomeShortcut.values.take(4));
    expect(find.textContaining('You have four shortcuts'), findsOneWidget);
  });

  testWidgets('fits on a narrow phone', (tester) async {
    await pump(
      tester,
      width: 320,
      home: chosen(['jyly', 'own:g1'], HomeShortcut.values.take(4).toList()),
    );
    await openEdit(tester);
    expect(tester.takeException(), isNull);
  });
}
