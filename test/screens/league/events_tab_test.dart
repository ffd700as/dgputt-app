import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/league/views/league/views/events/events.dart';
import 'package:dgputt/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _League extends ChangeNotifier implements ActiveLeagueProvider {
  _League(this.eventSummaries);

  @override
  final List<LeagueEvent> eventSummaries;

  @override
  bool get eventSummariesFailed => false;

  @override
  bool get isAdmin => false;

  @override
  LeagueInstance get activeLeague => LeagueInstance(
    id: 'l',
    activeSeasonId: 'now',
    seasons: const [
      LeagueSeason(id: 'now', title: 'This season'),
      LeagueSeason(id: 'old', title: 'Last season'),
    ],
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Event extends ChangeNotifier implements LeagueEventProvider {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Settings extends ChangeNotifier implements SettingsProvider {
  @override
  String get units => 'Meter';

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  LeagueEvent event(
    String title,
    int daysFromNow, {
    bool finished = false,
    int round = 0,
    String season = 'now',
  }) => LeagueEvent(
    id: title,
    title: title,
    date: DateTime.now().add(Duration(days: daysFromNow)).toIso8601String(),
    format: EventFormat.stormputt,
    finished: finished,
    currentRound: round,
    seasonId: season,
  );

  Future<void> pump(WidgetTester t, List<LeagueEvent> events) => t.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<ActiveLeagueProvider>(
          create: (_) => _League(events),
        ),
        ChangeNotifierProvider<LeagueEventProvider>(create: (_) => _Event()),
        ChangeNotifierProvider<SettingsProvider>(create: (_) => _Settings()),
      ],
      child: MaterialApp(
        theme: theme(t.view),
        home: const Scaffold(body: Events()),
      ),
    ),
  );

  testWidgets('shows the last event held when none is coming', (t) async {
    await pump(t, [
      event('Newest', -3, finished: true),
      event('Older', -10, finished: true),
    ]);
    expect(find.text('Latest Event'), findsOneWidget);
    expect(find.text('Newest'), findsOneWidget);
    expect(find.text('Older'), findsNothing);
    expect(find.text('Finished Events'), findsOneWidget);
  });

  testWidgets('an event nobody started is not the next one', (t) async {
    // Every day of the month, as only the day used to be compared.
    for (int days = 1; days <= 31; days++) {
      await pump(t, [
        event('Held', -40, finished: true),
        event('Never started', -days),
      ]);
      expect(find.text('Next Event'), findsNothing, reason: '$days days');
      expect(find.text('Held'), findsOneWidget, reason: '$days days');
      expect(find.text('Incomplete Events'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('goes back to an earlier season if it has to', (t) async {
    await pump(t, [event('Final', -200, finished: true, season: 'old')]);
    expect(find.text('Latest Event'), findsOneWidget);
    expect(find.text('Final'), findsOneWidget);
  });

  testWidgets('shows an unfinished event if that is all there is', (t) async {
    await pump(t, [event('Never started', -5)]);
    expect(find.text('Latest Event'), findsOneWidget);
    expect(find.text('Never started'), findsOneWidget);
  });

  testWidgets('leaves it out with an event coming or on', (t) async {
    final held = event('Held', -3, finished: true);
    await pump(t, [held, event('Coming', 4)]);
    expect(find.text('Next Event'), findsOneWidget);
    expect(find.text('Coming'), findsOneWidget);
    expect(find.text('Latest Event'), findsNothing);

    await t.pumpWidget(const SizedBox());
    await pump(t, [held, event('Today', 0)]);
    expect(find.text('Next Event'), findsOneWidget);
    expect(find.text('Latest Event'), findsNothing);

    await t.pumpWidget(const SizedBox());
    await pump(t, [held, event('On', 0, round: 1)]);
    expect(find.text('Ongoing Event'), findsOneWidget);
    expect(find.text('Latest Event'), findsNothing);
  });
}
