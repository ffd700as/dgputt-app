import 'package:dgputt/components/games/score_buttons.dart';
import 'package:dgputt/models/custom_game.dart';
import 'package:dgputt/models/custom_game_icon.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/providers/custom_games_provider.dart';
import 'package:dgputt/providers/home_screen_provider.dart';
import 'package:dgputt/providers/profile_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/providers/tag_provider.dart';
import 'package:dgputt/screens/custom_game/edit_game_screen.dart';
import 'package:dgputt/screens/custom_game/play_game_screen.dart';
import 'package:dgputt/screens/putt/components/my_games_section.dart';
import 'package:dgputt/services/custom_game/custom_game_service.dart';
import 'package:dgputt/theme/theme.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/services.dart' show SystemChannels;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_firebase_auth.dart';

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
  Future<void> delete(String uid, String id) async => stored.remove(id);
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
        ],
        child: MaterialApp(
          theme: buildAppTheme(Brightness.light, tester.view),
          home: home,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Widget section({bool locked = false}) => Scaffold(
    body: CustomScrollView(
      slivers: [
        MyGamesSection(
          locked: locked,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            childAspectRatio: 2.2,
          ),
        ),
      ],
    ),
  );

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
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

  testWidgets('a game needs a name before it is saved', (tester) async {
    await pump(tester, section());
    await tapText(tester, 'create game');
    await tapText(tester, 'Save game');
    expect(find.text('Give the game a name'), findsOneWidget);
    expect(games.stored, isEmpty);
  });

  testWidgets('a new game shows up on the practice page', (tester) async {
    await pump(tester, section());
    await tapText(tester, 'create game');
    await tester.enterText(find.byType(TextField).first, 'Garage ladder');
    await tapText(tester, 'Add station');
    await tapText(tester, 'Save game');
    expect(games.stored.values.single.config.stations, hasLength(2));
    expect(games.stored.values.single.config.savesToStats, isTrue);
    expect(find.text('garage ladder'), findsOneWidget);
  });

  testWidgets('keeps the chosen icon and statistics choice', (tester) async {
    await pump(tester, section());
    await tapText(tester, 'create game');
    await tester.enterText(find.byType(TextField).first, 'Garage ladder');
    await tester.tap(find.byIcon(Icons.emoji_events));
    await tester.tap(find.byType(Switch));
    await tapText(tester, 'Save game');
    expect(games.stored.values.single.icon, CustomGameIcon.trophy);
    expect(games.stored.values.single.countInTotals, isFalse);
    expect(find.byIcon(Icons.emoji_events), findsOneWidget);
  });

  testWidgets('two games cannot have the same name', (tester) async {
    games.stored['g1'] = game();
    await pump(tester, section());
    await tapText(tester, 'create game');
    await tester.enterText(find.byType(TextField).first, 'garage LADDER');
    await tapText(tester, 'Save game');
    expect(find.text('You already have a game with this name'), findsOneWidget);
    expect(games.stored, hasLength(1));
  });

  testWidgets('stays on the game when saving fails', (tester) async {
    await pump(tester, section());
    await tapText(tester, 'create game');
    await tester.enterText(find.byType(TextField).first, 'Garage ladder');
    games.offline = true;
    await tapText(tester, 'Save game');
    expect(find.byType(EditGameScreen), findsOneWidget);
    expect(find.text('Not saved'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
  });

  testWidgets('without a subscription, nothing can be created', (tester) async {
    await pump(tester, section(locked: true));
    expect(find.byIcon(Icons.lock), findsOneWidget);
    expect(find.byIcon(Icons.add), findsNothing);
  });

  testWidgets('plays every station and adds up the points', (tester) async {
    await pump(tester, PlayGameScreen(game: game(weight: 2)));
    expect(find.text('Station 1 of 2'), findsOneWidget);
    expect(tester.widget<AppBar>(find.byType(AppBar)).backgroundColor!.a, 1);
    await tester.tap(find.widgetWithText(ScoreButton, '3'));
    await tester.pumpAndSettle();
    expect(find.text('3 / 15'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.backspace));
    await tester.pumpAndSettle();
    expect(find.text('0 / 15'), findsOneWidget);
    await tester.tap(find.widgetWithText(ScoreButton, '3'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ScoreButton, '5'));
    await tester.pumpAndSettle();
    expect(find.text('Save & Finish'), findsOneWidget);
    expect(find.textContaining('13'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  for (final putts in [1, 2, 6, 10]) {
    testWidgets('has a button for every score with $putts putts', (
      tester,
    ) async {
      await pump(tester, PlayGameScreen(game: game(putts: putts)));
      for (int n = 0; n <= putts; n++) {
        expect(find.widgetWithText(ScoreButton, '$n'), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }
}
