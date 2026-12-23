import 'package:dgputt/components/progress/putts_hits_graph_table.dart';
import 'package:dgputt/providers/league/active_league/stats_comparison.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/league/views/league/views/your_rounds/components/hits_per_distance_chart.dart';
import 'package:dgputt/services/league/league_stats_totals_service.dart';
import 'package:dgputt/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('compares only distances the player has putted from', (t) async {
    SharedPreferences.setMockInitialValues({});
    List<int> at(Map<int, int> v) => [for (int i = 0; i < 12; i++) v[i] ?? 0];
    final other = PuttTotals()
      ..add(0, 0, [
        for (int i = 0; i < 12; i++) (index: i, hits: 5, putts: 10),
      ]);
    await t.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => SettingsProvider(),
        child: MaterialApp(
          theme: theme(t.view),
          home: Scaffold(
            body: SingleChildScrollView(
              child: HitsPerDistanceChart(
                dst: [for (int i = 4; i < 16; i++) '${i}m'],
                hitsOverride: at({3: 80, 4: 30}),
                puttsOverride: at({3: 100, 4: 100}),
                comparison: StatsComparison(
                  choice: const CompareChoice.player('a'),
                  label: 'Ada Berg',
                  shortLabel: 'Ada',
                  putts: other,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await t.pump();
    final graph = t.widget<PuttsHitsComparisonGraph>(
      find.byType(PuttsHitsComparisonGraph),
    );
    expect([for (final d in graph.data) d.dst], ['7m', '8m']);
    expect([for (final d in graph.compareData!) d.putts], [10, 10]);
    expect(find.text('You are ahead of Ada from 7m.'), findsOneWidget);
    expect(find.text('Ada'), findsOneWidget);
  });
}
