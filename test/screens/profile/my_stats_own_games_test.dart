import 'package:dgputt/models/custom_game.dart';
import 'package:dgputt/models/custom_game_icon.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/station_variant.dart';
import 'package:dgputt/providers/custom_games_provider.dart';
import 'package:dgputt/screens/profile/views/my_stats.dart';
import 'package:dgputt/screens/progress/components/small_progress_card.dart';
import 'package:dgputt/services/custom_game/custom_game_service.dart';
import 'package:dgputt/theme/theme.dart';
import 'package:dgputt/utils/custom_game_round.dart';
import 'package:firebase_core/firebase_core.dart';
// ignore: depend_on_referenced_packages
import 'package:firebase_core_platform_interface/test.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/fake_event_database.dart';
import '../../helpers/fake_firebase_auth.dart';

class _Games extends Fake implements CustomGameService {
  List<CustomGame> games = [];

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

  final CustomGame ladder = CustomGame.draft()
      .withName('Garage ladder')
      .copyWith(id: 'g1', icon: CustomGameIcon.ladder);

  Map<String, Object?> round(String game, int minute, [CustomGame? own]) => {
    'game': game,
    'score': 3,
    'hits': 3,
    'putts': 5,
    'dateTime': DateTime(2026, 12, 25, 12, minute).toIso8601String(),
    if (own != null) ...{
      'stations': {'name': own.name},
      ...customGameRoundFields(own),
    },
  };

  Future<void> open(WidgetTester tester, List<CustomGame> games) async {
    final key = StationVariant.gameFor(RoundEnd.allStations);
    final db = FakeEventDatabase()
      ..write('', {
        'a': round('stormputt', 1),
        'b': round('${key}0a', 2, ladder),
        'c': round('${key}0a', 3, ladder.copyWith(countInTotals: false)),
      });
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => CustomGamesProvider(service: _Games()..games = games),
        child: MaterialApp(
          theme: buildAppTheme(Brightness.light, tester.view),
          home: MyStats(rounds: db.ref),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('own games are listed by their name and icon', (tester) async {
    await open(tester, [ladder]);
    expect(find.text('Garage ladder'), findsNWidgets(2));
    expect(find.byIcon(Icons.stairs), findsNWidgets(2));
    expect(find.text('Not in totals'), findsOneWidget);
    expect(find.text('Stations Score'), findsNothing);
    expect(find.text('StormPutt'), findsOneWidget);
  });

  testWidgets('a deleted game keeps the name it was played under', (
    tester,
  ) async {
    await open(tester, []);
    expect(find.text('Garage ladder'), findsNWidgets(2));
  });

  testWidgets('the list can show one own game', (tester) async {
    await open(tester, [ladder.withName('Basement')]);
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -2000));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Basement').last);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(ListView),
        matching: find.text('StormPutt'),
      ),
      findsNothing,
    );
    expect(find.text('Not in totals'), findsOneWidget);
  });

  testWidgets('PB and average follow the way the game is won', (tester) async {
    final game = ladder.copyWith(
      config: ladder.config.copyWith(roundEnd: RoundEnd.time),
    );
    final key = StationVariant.gameKeyFor(game.config);
    final db = FakeEventDatabase()
      ..write('', {
        'a': {...round(key, 1, game), 'score': 125},
        'b': {...round(key, 2, game), 'score': 90},
        'c': {
          ...round(key, 3, game),
          'score': 20,
          'tags': ['Incomplete'],
        },
      });
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => CustomGamesProvider(service: _Games()..games = [game]),
        child: MaterialApp(
          theme: buildAppTheme(Brightness.light, tester.view),
          home: MyStats(rounds: db.ref),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).last, const Offset(0, -2000));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Garage ladder').last);
    await tester.pumpAndSettle();
    String card(String subtitle) => tester
        .widgetList<SmallProgressCard>(find.byType(SmallProgressCard))
        .firstWhere((c) => c.subtitle == subtitle)
        .data!;
    expect(card('PB'), '1:30');
    expect(card('AVG SCORE'), '1:48');
  });

  testWidgets('the longest name fits on a narrow phone', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await open(tester, [ladder.withName('W' * CustomGame.maxNameLength)]);
    expect(tester.takeException(), isNull);
  });
}
