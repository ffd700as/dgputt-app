import 'package:dgputt/components/progress/game_selector.dart';
import 'package:dgputt/models/custom_game.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/game.dart';
import 'package:dgputt/models/station_variant.dart';
import 'package:dgputt/providers/progress_games_provider.dart';
import 'package:dgputt/screens/progress/components/own_game_progress.dart';
import 'package:dgputt/services/custom_game/own_game_rounds.dart';
import 'package:dgputt/theme/theme.dart';
import 'package:dgputt/utils/custom_game_round.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

void main() {
  setUpAll(() async {
    // The test font is wider than any real one.
    for (final weight in ['regular', '500', '600', '700', '800']) {
      await (FontLoader(
        'Inter_$weight',
      )..addFont(rootBundle.load('assets/fonts/Roboto-Regular.ttf'))).load();
    }
  });

  final game = CustomGame.draft()
      .withName('Garage')
      .copyWith(id: 'g1', countInTotals: false);

  Future<void> pump(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(360, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => ProgressGamesProvider(initialGame: 'own:g1'),
        child: MaterialApp(
          theme: buildAppTheme(Brightness.light, tester.view),
          home: Scaffold(body: SingleChildScrollView(child: child)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Map<String, Object?> round(CustomGame g, int score) => {
    'game': StationVariant.gameKeyFor(g.config),
    'score': score,
    'hitsPerDst': [0, 4],
    'puttsPerDst': [0, 5],
    'dateTime': DateTime(2026, 12, 5).toIso8601String(),
    ...customGameRoundFields(g),
  };

  Widget progress(
    CustomGame g, {
    required LoadGameRounds load,
    DateTime? since,
  }) => OwnGameProgress(
    game: g,
    dst: const ['4m', '5m', '6m'],
    compareData: const [],
    since: since,
    refreshedWith: null,
    loadRounds: load,
  );

  testWidgets('shows results, also for a game kept out of the totals', (
    tester,
  ) async {
    await pump(
      tester,
      progress(game, load: (_) async => [round(game, 4), round(game, 5)]),
    );
    expect(find.text('4.5'), findsOneWidget);
    expect(find.text('BEST SCORE'), findsOneWidget);
    expect(find.text('Putts and hits'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a time is shown as a time', (tester) async {
    final timed = game.copyWith(
      config: game.config.copyWith(roundEnd: RoundEnd.time),
    );
    await pump(tester, progress(timed, load: (_) async => [round(timed, 75)]));
    expect(find.text('1:15'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a setup without rounds says so', (tester) async {
    await pump(tester, progress(game, load: (_) async => []));
    expect(find.textContaining('No rounds with this setup'), findsOneWidget);
  });

  testWidgets('older rounds do not count as never played', (tester) async {
    await pump(
      tester,
      progress(
        game,
        load: (_) async => [round(game, 4)],
        since: DateTime(2027),
      ),
    );
    expect(find.text('No rounds in this period.'), findsOneWidget);
  });

  testWidgets('a failed load can be tried again', (tester) async {
    int calls = 0;
    await pump(
      tester,
      progress(
        game,
        load: (_) async {
          if (++calls == 1) throw Exception('offline');
          return [round(game, 4)];
        },
      ),
    );
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Results'), findsOneWidget);
  });

  testWidgets('own games can be picked after the built-in ones', (
    tester,
  ) async {
    String? picked;
    await pump(
      tester,
      GameSelector(
        selectedGame: 'stormputt',
        games: const [GameType.stormputt],
        ownGames: [game],
        dst: const [],
        onChanged: (value) => picked = value,
      ),
    );
    await tester.tap(find.text('StormPutt'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Garage').last);
    await tester.pumpAndSettle();
    expect(picked, 'own:g1');
  });
}
