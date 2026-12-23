import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/services/league/league_stats_totals_service.dart';
import 'package:dgputt/services/league/season_putts_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const seasons = [
    LeagueSeason(id: 'c', title: '2026'),
    LeagueSeason(id: 'a', title: '2024'),
    LeagueSeason(id: 'b', title: '2025'),
    LeagueSeason(id: 'd', title: '2027'),
  ];

  LeagueEvent event(String? season, String date) =>
      LeagueEvent(seasonId: season, date: date);

  EventPutts played(LeagueEvent event, int hits, int putts) =>
      EventPutts(event)
        ..player.add(hits, putts, [(index: 1, hits: hits, putts: putts)]);

  test('adds up each season, oldest first', () {
    final c = event('c', '2026-02-01');
    final a1 = event('a', '2024-02-01');
    final a2 = event('a', '2024-03-01');
    final result = SeasonPuttsService.of(
      events: [c, a2, a1],
      played: [played(c, 9, 10), played(a1, 5, 10), played(a2, 7, 20)],
      seasons: seasons,
    );
    expect([for (final s in result) s.season.title], ['2024', '2026']);
    expect(result.first.putts.hits, 12);
    expect(result.first.putts.putts, 30);
    expect(result.first.putts.puttsPerDst[1], 30);
    expect(result.last.putts.putts, 10);
  });

  test('keeps a season sat out in between, not before or after', () {
    final events = [
      event('a', '2024-02-01'),
      event('b', '2025-02-01'),
      event('c', '2026-02-01'),
      event('d', '2027-02-01'),
    ];
    List<(String, int)> of(List<int> playedIn) => [
      for (final s in SeasonPuttsService.of(
        events: events,
        played: [for (final i in playedIn) played(events[i], 5, 10)],
        seasons: seasons,
      ))
        (s.season.title, s.putts.putts),
    ];
    expect(of([0, 2]), [('2024', 10), ('2025', 0), ('2026', 10)]);
    expect(of([1, 2]), [('2025', 10), ('2026', 10)]);
    expect(of([]), isEmpty);
  });

  test('leaves out events with no season or a deleted one', () {
    final events = [event(null, '2024-02-01'), event('gone', '2025-02-01')];
    expect(
      SeasonPuttsService.of(
        events: events,
        played: [for (final e in events) played(e, 5, 10)],
        seasons: seasons,
      ),
      isEmpty,
    );
  });
}
