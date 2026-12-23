import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/season_mode.dart';
import 'package:dgputt/services/league/practice_putts_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Map<String, Object?> round(
    String at, {
    Object? tags,
    bool deleted = false,
    Object? hits = const [0, 7],
    Object? putts = const [0, 10],
  }) => {
    'dateTime': at,
    'hits': 7,
    'putts': 10,
    'hitsPerDst': hits,
    'puttsPerDst': putts,
    'tags': ?tags,
    if (deleted) 'isDeleted': true,
  };

  test('leaves league rounds and deleted rounds out', () {
    final rounds = PracticePuttsService.parse({
      'a': round('2026-10-01T10:00:00'),
      'b': round('2026-10-01T10:00:00', tags: ['Garage']),
      'c': round('2026-10-01T10:00:00', tags: ['League']),
      'd': round('2026-10-01T10:00:00', tags: ['Cornhole league']),
      'e': round('2026-10-01T10:00:00', tags: {'0': 'League'}),
      'f': round('2026-10-01T10:00:00', deleted: true),
      'g': 'not a round',
    });
    expect(rounds, hasLength(2));
    final total = PracticePuttsService.total(rounds);
    expect((total.hits, total.putts, total.rounds), (14, 20, 2));
    expect((total.hitsPerDst[1], total.puttsPerDst[1]), (14, 20));
  });

  test('reads distances stored as a map and rounds without any', () {
    final total = PracticePuttsService.total(
      PracticePuttsService.parse({
        'a': round('x', hits: {'3': 4}, putts: {'3': 6}),
        'b': round('x', hits: null, putts: null),
      }),
    );
    expect(total.putts, 20);
    expect((total.hitsPerDst[3], total.puttsPerDst[3]), (4, 6));
  });

  test('no rounds at all', () {
    expect(PracticePuttsService.parse(null), isEmpty);
  });

  test('counts only the period, its first day included', () {
    final rounds = PracticePuttsService.parse({
      'before': round('2026-07-31T23:59:00'),
      'first': round('2026-08-01T00:00:00'),
      'last': round('2027-07-31T23:59:00'),
      'after': round('2027-08-01T00:00:00'),
      'undated': round('?'),
    });
    final total = PracticePuttsService.total(
      rounds,
      period: (from: DateTime(2026, 8), until: DateTime(2027, 8)),
    );
    expect(total.rounds, 2);
  });

  group('periodOf', () {
    LeagueInstance league(SeasonMode mode, String title) => LeagueInstance(
      seasonMode: mode,
      activeSeasonId: 'now',
      seasons: [
        LeagueSeason(id: 's', title: title),
        const LeagueSeason(id: 'now', title: 'Now'),
      ],
      events: [
        for (final (String season, String date) in const [
          ('s', '2026-03-10'),
          ('s', '2026-01-05'),
          ('now', '2026-09-01'),
        ])
          LeagueEvent()
            ..seasonId = season
            ..date = date,
      ],
    );

    test('automatic seasons go by their name', () {
      expect(
        PracticePuttsService.periodOf(
          league(SeasonMode.splitYear, '2026/2027'),
          's',
        ),
        (from: DateTime(2026, 8), until: DateTime(2027, 8)),
      );
      expect(
        PracticePuttsService.periodOf(
          league(SeasonMode.calendarYear, '2026'),
          's',
        ),
        (from: DateTime(2026), until: DateTime(2027)),
      );
    });

    test('manual seasons go by their events', () {
      final manual = league(SeasonMode.manual, 'Winter');
      expect(PracticePuttsService.periodOf(manual, 's'), (
        from: DateTime(2026, 1, 5),
        until: DateTime(2026, 3, 11),
      ));
      expect(PracticePuttsService.periodOf(manual, 'now'), (
        from: DateTime(2026, 9),
        until: null,
      ));
    });

    test('all seasons is all time', () {
      expect(
        PracticePuttsService.periodOf(league(SeasonMode.manual, 'W'), null),
        isNull,
      );
    });
  });
}
