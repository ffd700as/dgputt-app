import 'package:dgputt/providers/league/active_league/stats_comparison.dart';
import 'package:dgputt/screens/league/views/league/views/your_rounds/components/compare_button.dart';
import 'package:dgputt/screens/league/views/league/views/your_rounds/components/compare_sheet.dart';
import 'package:dgputt/services/league/league_stats_totals_service.dart';
import 'package:dgputt/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  PuttTotals putts(int hits, int putts) => PuttTotals()..add(hits, putts, []);

  CompareChoice? picked;

  Future<void> open(
    WidgetTester tester, {
    int players = 12,
    CompareChoice selected = CompareChoice.league,
    Future<PuttTotals> Function()? practice,
    Future<List<Standing>> Function()? standings,
  }) async {
    picked = null;
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final totals = LeagueStatsTotals()..league.add(66, 100, []);
    for (int i = 0; i < players; i++) {
      totals.byUid['$i'] = putts(5, 10);
    }
    await tester.pumpWidget(
      MaterialApp(
        theme: theme(tester.view),
        home: Scaffold(
          body: Builder(
            builder: (context) => CompareButton(
              label: 'League average',
              onTap: () async =>
                  picked = await showModalBottomSheet<CompareChoice>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => CompareSheet(
                      selected: selected,
                      me: 'me',
                      totals: totals,
                      candidates: [
                        for (int i = 0; i < players; i++)
                          CompareCandidate(
                            uid: '$i',
                            name: 'Player ${String.fromCharCode(65 + i)}',
                            putts: putts(5, 10),
                          ),
                      ],
                      oneSeason: true,
                      practice: (practice ?? () async => putts(1540, 2000))(),
                      standings:
                          (standings ??
                          () async => const [
                            (uid: '3', place: 1),
                            (uid: 'me', place: 2),
                          ])(),
                      lastCompared: Future.value(),
                    ),
                  ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Compare with'));
    await tester.pumpAndSettle();
  }

  testWidgets('league and practice first, then suggestions', (t) async {
    await open(t);
    expect(find.text('All 12 players'), findsOneWidget);
    expect(find.text('77%'), findsOneWidget);
    expect(find.text('2,000 putts'), findsOneWidget);
    expect(find.text('Just ahead of you, 1st'), findsOneWidget);
    expect(find.text('All players'), findsOneWidget);
  });

  testWidgets('one tap picks and closes', (t) async {
    await open(t);
    await t.tap(find.text('My practice'));
    await t.pumpAndSettle();
    expect(picked, CompareChoice.practice);
    expect(find.byType(CompareSheet), findsNothing);
  });

  testWidgets('search narrows the list and picks a player', (t) async {
    await open(t);
    await t.enterText(find.byType(TextField), 'yer k');
    await t.pumpAndSettle();
    expect(find.text('1 player'), findsOneWidget);
    expect(find.text('League average'), findsOneWidget); // The button behind.
    await t.tap(find.textContaining('Player K', findRichText: true));
    await t.pumpAndSettle();
    expect(picked, const CompareChoice.player('10'));
  });

  testWidgets('the keyboard stays while searching', (t) async {
    await open(t);
    await t.tap(find.byType(TextField));
    await t.pump();
    final field = t.state(find.byType(EditableText));
    // As typed: into the field that has focus, one letter at a time.
    for (final String text in ['p', 'pl', '']) {
      t.testTextInput.enterText(text);
      await t.pumpAndSettle();
      expect(t.state(find.byType(EditableText)), same(field));
      expect(t.testTextInput.hasAnyClients, isTrue);
    }
  });

  testWidgets('search without a match, then cleared', (t) async {
    await open(t);
    await t.enterText(find.byType(TextField), 'zz');
    await t.pumpAndSettle();
    expect(find.text('No players found'), findsOneWidget);
    await t.tap(find.byTooltip('Clear search'));
    await t.pumpAndSettle();
    expect(find.text('All players'), findsOneWidget);
  });

  testWidgets('turns off, and offers it only when on', (t) async {
    await open(t);
    await t.tap(find.text('Turn off'));
    await t.pumpAndSettle();
    expect(picked, CompareChoice.none);
    await open(t, selected: CompareChoice.none);
    expect(find.text('Turn off'), findsNothing);
  });

  testWidgets('a small league is one list without search', (t) async {
    await open(t, players: 5);
    expect(find.text('Players'), findsOneWidget);
    expect(find.text('Suggested'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Just ahead of you, 1st'), findsOneWidget);
  });

  testWidgets('failed loads leave the rest usable', (t) async {
    await open(
      t,
      practice: () async => throw Exception('offline'),
      standings: () async => throw Exception('offline'),
    );
    expect(find.text('Could not be loaded'), findsOneWidget);
    await t.tap(find.text('My practice'));
    await t.pumpAndSettle();
    expect(picked, isNull);
    await t.tap(find.text('Player A'));
    await t.pumpAndSettle();
    expect(picked, const CompareChoice.player('0'));
  });

  testWidgets('practice without putts cannot be picked', (t) async {
    await open(t, practice: () async => PuttTotals());
    expect(find.text('No practice putts this season'), findsOneWidget);
    await t.tap(find.text('My practice'));
    await t.pumpAndSettle();
    expect(picked, isNull);
  });

  testWidgets('holds large text', (t) async {
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.platformDispatcher.clearAllTestValues);
    await open(t);
    expect(t.takeException(), isNull);
  });
}
