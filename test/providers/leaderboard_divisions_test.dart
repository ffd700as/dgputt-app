import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league/active_league/leaderboard_provider.dart';
import 'package:flutter_test/flutter_test.dart';

LeagueEvent event(
  String? season,
  Map<String, String?> divisions, {
  bool enabled = true,
  bool finished = true,
  EventFormat format = EventFormat.stormputt,
}) => LeagueEvent(
  seasonId: season,
  format: format,
  finished: finished,
  divisionsEnabled: enabled,
  // Offered at sign-up, not necessarily played.
  divisions: ['FA1'],
  players: {
    for (final e in divisions.entries) e.key: {'division': e.value},
  },
);

void main() {
  const played = LeaderboardProvider.divisionsPlayed;

  test('only the divisions played in the season', () {
    final events = [
      event('old', {'a': 'MPO', 'b': 'FPO'}),
      event('new', {'a': 'mp40 ', 'c': null}),
    ];
    expect(played(events, seasonFilter: 'new'), ['MP40']);
    expect(played(events, seasonFilter: 'old'), ['FPO', 'MPO']);
    expect(played(events), ['FPO', 'MP40', 'MPO']);
  });

  test('a season without divisions has none, whatever players carry', () {
    final events = [
      event('old', {'a': 'MPO'}),
      event('new', {'a': 'MPO'}, enabled: false),
    ];
    expect(played(events, seasonFilter: 'new'), isEmpty);
  });

  test('an event without divisions borrows from the same season', () {
    final events = [
      event('new', {'a': 'MP40'}),
      event(
        'new',
        {'a': null, 'b': null},
        enabled: false,
        format: EventFormat.cornhole,
      ),
    ];
    expect(
      played(
        events,
        seasonFilter: 'new',
        formatFilter: LeaderboardFormatFilter.cornhole,
      ),
      ['MP40'],
    );
  });

  test('unfinished events and other formats are not in the table', () {
    final events = [
      event('new', {'a': 'MPO'}, finished: false),
      event('new', {'b': 'FPO'}, format: EventFormat.cornhole),
    ];
    expect(played(events, seasonFilter: 'new'), ['FPO']);
    expect(
      played(
        events,
        seasonFilter: 'new',
        formatFilter: LeaderboardFormatFilter.stormputt,
      ),
      isEmpty,
    );
  });
}
