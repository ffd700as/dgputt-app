import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league/active_league/stats_comparison.dart';
import 'package:dgputt/screens/league/views/league/views/your_rounds/components/stats_summary.dart';
import 'package:dgputt/services/league/league_stats_totals_service.dart';
import 'package:dgputt/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pump(
    WidgetTester tester,
    LeagueStatsTotals totals, [
    StatsComparison? comparison,
  ]) => tester.pumpWidget(
    MaterialApp(
      theme: theme(tester.view),
      home: Scaffold(
        body: StatsSummary(totals: totals, comparison: comparison),
      ),
    ),
  );

  void fill(PuttTotals t, {required int core, required int edge}) {
    t.putts = 60;
    t.hits = 3 * core + 3 * edge;
    for (int i = 1; i <= 6; i++) {
      t.puttsPerDst[i] = 10;
      t.hitsPerDst[i] = i <= 3 ? core : edge;
    }
  }

  testWidgets('shows my numbers with the league under C1', (t) async {
    final totals = LeagueStatsTotals()
      ..events.addAll(List.filled(4, EventPutts(LeagueEvent())));
    fill(totals.player, core: 9, edge: 5);
    fill(totals.league, core: 8, edge: 6);
    await pump(
      t,
      totals,
      StatsComparison(
        choice: CompareChoice.league,
        label: 'League average',
        shortLabel: 'League',
        putts: totals.league,
      ),
    );
    for (final String text in ['60', 'PUTTS', '4', 'EVENTS', '70%', 'HITS']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text('90%'), findsOneWidget);
    expect(find.text('League 80%'), findsOneWidget);
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('League 60%'), findsOneWidget);
    expect(find.text('C1X'), findsOneWidget);
  });

  testWidgets('shows only my numbers when nothing is compared', (t) async {
    final totals = LeagueStatsTotals()..events.add(EventPutts(LeagueEvent()));
    fill(totals.player, core: 9, edge: 5);
    await pump(t, totals);
    expect(find.text('90%'), findsOneWidget);
    expect(find.textContaining('League'), findsNothing);
  });

  testWidgets('leaves C1 out when no putt has a C1 distance', (t) async {
    final totals = LeagueStatsTotals()..events.add(EventPutts(LeagueEvent()));
    totals.player
      ..putts = 10
      ..hits = 5;
    await pump(t, totals);
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('C1 CORE'), findsNothing);
  });

  testWidgets('shows nothing before there are putts', (t) async {
    await pump(t, LeagueStatsTotals());
    expect(find.text('PUTTS'), findsNothing);
  });
}
