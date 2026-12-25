import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/valid_rounds_share.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/providers/league/active_league/leaderboard_provider.dart';
import 'package:dgputt/screens/league/views/league/views/leaderboard/leaderboard.dart';
import 'package:dgputt/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _League extends ChangeNotifier implements ActiveLeagueProvider {
  @override
  final LeagueInstance activeLeague = LeagueInstance(
    format: EventFormat.cornhole,
    events: [
      LeagueEvent(format: EventFormat.cornhole),
      LeagueEvent(format: EventFormat.stormputt),
    ],
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Board extends ChangeNotifier implements LeaderboardProvider {
  @override
  List<String> availableDivisions({
    String? seasonFilter,
    LeaderboardFormatFilter? formatFilter,
  }) => [if (formatFilter == null) 'MP40' else 'MPO'];

  @override
  Future<List<Map<String, dynamic>>> getOverallStandings({
    String? divisionFilter,
    String? seasonFilter,
    LeaderboardFormatFilter? formatFilter,
    bool rankByMatchWins = false,
    ValidRoundsShare? validRoundsShare,
    bool withNames = true,
    Map<String, Object?>? matches,
  }) async => [
    {
      'uid': 'kari',
      'player': 'Kari',
      'matches': 3,
      'matchWins': 2,
      'matchLosses': 1,
      'points': 40,
      'events': 4,
      'eventWins': 1,
      'hitPct': 61.6,
    },
  ];

  @override
  Future<List<Map<String, dynamic>>> getLeaderboardPlayers(
    ValidRoundsShare? validRoundsShare, {
    String? divisionFilter,
    String? seasonFilter,
    LeaderboardFormatFilter? formatFilter,
  }) async => [
    {
      'uid': 'kari',
      'player': 'Kari',
      'bestRounds': 214,
      'rounds': 8,
      'overallHitPercent': 74.3,
    },
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  testWidgets('columns and divisions follow the format', (t) async {
    t.view.physicalSize = const Size(1200, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<ActiveLeagueProvider>(
            create: (_) => _League(),
          ),
          ChangeNotifierProvider<LeaderboardProvider>(create: (_) => _Board()),
        ],
        child: MaterialApp(
          theme: theme(t.view),
          home: const Scaffold(body: LeaderboardContent()),
        ),
      ),
    );
    await t.pumpAndSettle();

    Future<void> pick(String from, String to) async {
      await t.tap(find.text(from));
      await t.pumpAndSettle();
      await t.tap(find.text(to).last);
      await t.pumpAndSettle();
    }

    void expectTable(List<String> there) {
      for (final String c in ['Player', 'Hit %', 'Kari', ...there]) {
        expect(find.text(c), findsOneWidget, reason: c);
      }
      const headers = ['Points', 'Score', 'Wins'];
      for (final String c in headers.where((h) => !there.contains(h))) {
        expect(find.text(c), findsNothing, reason: c);
      }
    }

    const standings = ['Points', '40', '4 events · 1 win', '62%'];

    expect(find.text('All divisions'), findsOneWidget);
    await pick('All divisions', 'MP40');
    expect(find.text('All divisions'), findsNothing);

    // Overall, in a league whose own format is Cornhole.
    expectTable(standings);

    await pick('Overall', 'StormPutt');
    // Nobody played MP40 there, so the choice does not follow along.
    expect(find.text('All divisions'), findsOneWidget);
    // A format opens on its Standings.
    expectTable(standings);

    await t.tap(find.text('Scores'));
    await t.pumpAndSettle();
    expectTable(['Score', '214', '8 rounds', '74%']);
    expect(find.byType(ExpansionTile), findsNothing);

    await pick('StormPutt', 'Cornhole');
    expectTable(['Wins', '2', '3 matches · 1 lost', '62%']);

    await t.tap(find.text('Standings'));
    await t.pumpAndSettle();
    expectTable(standings);
  });
}
