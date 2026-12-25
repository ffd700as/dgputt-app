import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/league_season_recap.dart';
import 'package:dgputt/services/league/league_season_recap_service.dart';
import 'package:flutter_test/flutter_test.dart';

LeagueEvent _event(
  String id,
  String date, {
  String? season,
  bool finished = true,
  EventFormat format = EventFormat.stormputt,
}) => LeagueEvent(
  id: id,
  date: date,
  seasonId: season,
  finished: finished,
  format: format,
);

void main() {
  List<FinishedSeason> find(
    List<LeagueEvent> events, {
    List<LeagueSeason>? seasons,
  }) => LeagueSeasonRecapService.finishedSeasons(
    LeagueInstance(seasonsEnabled: seasons != null, seasons: seasons),
    events,
    2026,
  );

  group('finished seasons', () {
    const seasons = [
      LeagueSeason(id: 'a', title: '2024/2025'),
      LeagueSeason(id: 'b', title: '2025/2026'),
      LeagueSeason(id: 'c', title: '2026/2027'),
    ];

    test('are those whose last event was in the first half of the year', () {
      final found = find([
        _event('1', '2025-03-11', season: 'a'),
        _event('3', '2026-03-24', season: 'b'),
        _event('2', '2025-09-02', season: 'b'),
        _event('4', '2026-09-01', season: 'c'),
      ], seasons: seasons);
      expect(found.single.title, '2025/2026');
      expect(found.single.events.map((e) => e.id), ['2', '3']);
    });

    test('count events without a season, as the leaderboard does', () {
      final found = find([
        _event('1', '2025-09-02', season: 'b'),
        _event('2', '2026-03-24', season: 'b'),
        _event('none', '2026-09-01'),
      ], seasons: seasons);
      expect(found.single.title, '2025/2026');
      expect(found.single.events.map((e) => e.id), ['1', '2', 'none']);
    });

    test('are over by the end of June', () {
      expect(find([_event('1', '2026-06-30')]), hasLength(1));
      expect(find([_event('1', '2026-07-01')]), isEmpty);
    });

    test('in a league without seasons run from August', () {
      final found = find([
        _event('old', '2025-05-01'),
        _event('1', '2025-10-01'),
        _event('2', '2026-04-01'),
      ]).single;
      expect(found.title, 'October 2025 to April 2026');
      expect(found.events.map((e) => e.id), ['1', '2']);
    });

    test('a league still playing in the autumn is not over', () {
      expect(
        find([
          _event('1', '2026-04-01'),
          _event('2', '2026-10-01', finished: false),
        ]),
        isEmpty,
      );
    });

    test('leave out an event that was never finished', () {
      final found = find([
        _event('1', '2026-01-10'),
        _event('2', '2026-02-10'),
        _event('3', '2026-03-10', finished: false),
      ]).single;
      expect(found.events, hasLength(2));
      expect(found.title, 'January to February');
    });

    test('nothing without dates or finished events', () {
      expect(find([_event('1', '')]), isEmpty);
      expect(find([_event('1', '2026-01-10', finished: false)]), isEmpty);
    });
  });

  group('result', () {
    Map<String, Object?> raw(String date, Map<String, int?> hits) => {
      'date': date,
      'finished': true,
      'format': 'stormputt',
      '_players': {
        for (final MapEntry(:key, :value) in hits.entries)
          key: {
            'uid': key,
            'rounds': [
              if (value == null)
                {'dns': true}
              else
                {'hits': value, 'putts': 36, 'finished': true},
            ],
          },
      },
    };

    Future<LeagueSeasonRecap?> build(Map<String, Object?> events, String uid) =>
        LeagueSeasonRecapService.build(
          league: LeagueInstance(id: 'l', title: 'Tuesday League'),
          season: (
            id: null,
            title: 'January to March',
            format: null,
            events: [
              for (final MapEntry(:key, :value) in events.entries)
                _event(key, (value! as Map)['date'] as String),
            ],
          ),
          rawEvents: events,
          uid: uid,
        );

    final events = {
      'e1': raw('2026-01-10', {'me': 30, 'kari': 20, 'ola': 10}),
      'e2': raw('2026-02-10', {'kari': 25, 'ola': 20}),
      'e3': raw('2026-03-10', {'me': 15, 'kari': 25, 'ola': 20}),
      'e4': raw('2026-03-17', {'me': null, 'kari': 25, 'ola': 20}),
    };

    test('has the final place, attendance and wins', () async {
      final recap = (await build(events, 'me'))!;
      expect(recap.league, 'Tuesday League');
      expect(recap.players, 3);
      expect(recap.events, [
        SeasonEventResult.won,
        SeasonEventResult.missed,
        SeasonEventResult.played,
        // Registered, but did not start.
        SeasonEventResult.missed,
      ]);
      expect(recap.attended, 2);
      expect(recap.wins, 1);
      expect(recap.points, greaterThan(0));

      expect((await build(events, 'kari'))!.place, 1);
      expect((await build(events, 'kari'))!.attended, 4);
    });

    test('is null for someone who played none of it', () async {
      expect(await build(events, 'stranger'), isNull);
    });
  });
}
