import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/providers/league/active_league/stats_comparison.dart';
import 'package:dgputt/providers/league/active_league/your_rounds_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/league/views/league/views/your_rounds/components/compare_button.dart';
import 'package:dgputt/screens/league/views/league/views/your_rounds/your_rounds.dart';
import 'package:dgputt/services/league/league_stats_totals_service.dart';
import 'package:dgputt/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _League extends ChangeNotifier implements ActiveLeagueProvider {
  @override
  LeagueInstance? get activeLeague => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Settings extends ChangeNotifier implements SettingsProvider {
  @override
  List<String> get dst => [for (int i = 0; i < 20; i++) '${i}m'];

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Rounds extends ChangeNotifier implements YourRoundsProvider {
  _Rounds(this.totals);

  @override
  final LeagueStatsTotals totals;

  @override
  List<Map<String, dynamic>> get yourRounds => const [];

  @override
  List<int> get totalHitsPerDst => totals.player.hitsPerDst;

  @override
  List<int> get totalPuttsPerDst => totals.player.puttsPerDst;

  @override
  List<PlayedEvent> get playedEvents => const [];

  @override
  StatsComparison? get comparison => StatsComparison(
    choice: CompareChoice.league,
    label: 'League average',
    shortLabel: 'League',
    putts: totals.league,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  Future<void> pump(
    WidgetTester t, {
    required bool hasAccess,
    bool played = true,
  }) async {
    t.view.physicalSize = const Size(1200, 4000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final totals = LeagueStatsTotals();
    if (played) {
      totals.events.add(EventPutts(LeagueEvent()));
      for (final PuttTotals p in [totals.player, totals.league]) {
        p.putts = 60;
        p.hits = 42;
        for (int i = 1; i <= 6; i++) {
          p.puttsPerDst[i] = 10;
          p.hitsPerDst[i] = 7;
        }
      }
    }
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ActiveLeagueProvider>(
            create: (_) => _League(),
          ),
          ChangeNotifierProvider<SettingsProvider>(create: (_) => _Settings()),
          ChangeNotifierProvider<YourRoundsProvider>(
            create: (_) => _Rounds(totals),
          ),
        ],
        child: MaterialApp(
          theme: theme(t.view),
          home: Scaffold(body: YourRoundsContent(hasAccess: hasAccess)),
        ),
      ),
    );
    await t.pump();
  }

  testWidgets('without a subscription only the boxes show', (t) async {
    await pump(t, hasAccess: false);
    for (final String box in [
      'PUTTS',
      'EVENTS',
      'HITS',
      'C1 CORE',
      'C1 EDGE',
      'C1X',
    ]) {
      expect(find.text(box), findsOneWidget, reason: box);
    }
    expect(find.textContaining('League '), findsNWidgets(3));
    expect(find.text('See Plans & Pricing'), findsOneWidget);
    expect(find.byType(CompareButton), findsNothing);
    expect(find.text('Hits per distance'), findsNothing);
    expect(find.text('All events'), findsNothing);
  });

  testWidgets('with a subscription everything shows', (t) async {
    await pump(t, hasAccess: true);
    expect(find.text('C1X'), findsOneWidget);
    expect(find.byType(CompareButton), findsOneWidget);
    expect(find.text('Hits per distance'), findsOneWidget);
    expect(find.text('See Plans & Pricing'), findsNothing);
  });

  testWidgets('without rounds the offer still shows', (t) async {
    await pump(t, hasAccess: false, played: false);
    expect(find.text('No rounds available.'), findsOneWidget);
    expect(find.text('See Plans & Pricing'), findsOneWidget);
  });
}
