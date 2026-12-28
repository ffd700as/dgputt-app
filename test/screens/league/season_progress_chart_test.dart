import 'package:dgputt/components/progress/progress_over_time_graph.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/screens/league/views/league/views/your_rounds/components/season_progress_chart.dart';
import 'package:dgputt/services/league/league_stats_totals_service.dart';
import 'package:dgputt/services/league/season_putts_service.dart';
import 'package:dgputt/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  SeasonPutts season(String title, int perDst, {int core = 0, int edge = 0}) {
    final PuttTotals putts = PuttTotals()
      ..add(3 * (core + edge) * perDst ~/ 100, 6 * perDst, [
        for (int i = 1; i <= 6; i++)
          (
            index: i,
            hits: (i <= 3 ? core : edge) * perDst ~/ 100,
            putts: perDst,
          ),
      ]);
    return (season: LeagueSeason(id: title, title: title), putts: putts);
  }

  Future<void> pump(WidgetTester tester, List<SeasonPutts> seasons) =>
      tester.pumpWidget(
        MaterialApp(
          theme: theme(tester.view),
          home: Scaffold(body: SeasonProgressChart(seasons: seasons)),
        ),
      );

  /// The names of the lines drawn.
  List<String> lines(WidgetTester tester) => [
    for (final l
        in tester
            .widget<SimpleProgressGraph>(find.byType(SimpleProgressGraph))
            .lines)
      l.name,
  ];

  testWidgets('shows putts and C1 for each season', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, [
      season('2025/2026', 100, core: 80, edge: 50),
      season('2026/2027', 200, core: 90, edge: 60),
    ]);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(lines(tester), ['C1 Core', 'C1 Edge', 'C1X']);
    expect(
      find.bySemanticsLabel(
        RegExp(
          r'2025/2026: 600 putts, C1 Core 80%, C1 Edge 50%, C1X \d+%\. '
          r'2026/2027: 1200 putts, C1 Core 90%, C1 Edge 60%, C1X \d+%',
        ),
      ),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('leaves C1 out with too few putts to compare', (tester) async {
    await pump(tester, [
      season('2025', 2, core: 50, edge: 50),
      season('2026', 200, core: 90, edge: 60),
    ]);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(lines(tester), isEmpty);
  });

  test('a season sat out has no C1 value', () {
    final data = SeasonProgressChart.dataOf([
      season('2024', 100, core: 80, edge: 50),
      season('2025', 0),
    ]);
    expect(data.first['C1 Core'], closeTo(0.8, 0.001));
    expect(data.last['putts'], 0);
    expect(data.last['C1 Core'], isNull);
    expect(data.last['C1X'], isNull);
  });

  test('shortens split-year seasons only', () {
    expect(SeasonProgressChart.shortTitle('2026/2027'), '26/\n27');
    expect(SeasonProgressChart.shortTitle('2026'), '2026');
    expect(SeasonProgressChart.shortTitle('Winter 1/2'), 'Winter 1/2');
  });

  test('needs two seasons with putts', () {
    final one = season('2025', 100, core: 80, edge: 50);
    expect(SeasonProgressChart.hasEnough([]), isFalse);
    expect(SeasonProgressChart.hasEnough([one]), isFalse);
    expect(SeasonProgressChart.hasEnough([one, season('2026', 0)]), isFalse);
    expect(SeasonProgressChart.hasEnough([one, one]), isTrue);
  });
}
