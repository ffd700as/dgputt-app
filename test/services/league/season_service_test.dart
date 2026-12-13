import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/season_mode.dart';
import 'package:dgputt/services/league/season_service.dart';
import 'package:flutter_test/flutter_test.dart';

LeagueEvent event(String id, String? date, {String? seasonId}) =>
    LeagueEvent(id: id, date: date, seasonId: seasonId);

void main() {
  group('titleFor', () {
    test('split year runs 1 August to 31 July', () {
      expect(
        SeasonService.titleFor(DateTime(2026, 8, 1), SeasonMode.splitYear),
        '2026/2027',
      );
      expect(
        SeasonService.titleFor(DateTime(2027, 7, 31), SeasonMode.splitYear),
        '2026/2027',
      );
      expect(
        SeasonService.titleFor(DateTime(2027, 8, 1), SeasonMode.splitYear),
        '2027/2028',
      );
      expect(
        SeasonService.titleFor(DateTime(2026, 1, 10), SeasonMode.splitYear),
        '2025/2026',
      );
    });

    test('calendar year is the year', () {
      expect(
        SeasonService.titleFor(DateTime(2027, 12, 31), SeasonMode.calendarYear),
        '2027',
      );
      expect(
        SeasonService.titleFor(DateTime(2027, 1, 1), SeasonMode.calendarYear),
        '2027',
      );
    });
  });

  group('matchesMode', () {
    test('split year wants consecutive years', () {
      expect(
        SeasonService.matchesMode('2026/2027', SeasonMode.splitYear),
        true,
      );
      expect(
        SeasonService.matchesMode('2026/2028', SeasonMode.splitYear),
        false,
      );
      expect(SeasonService.matchesMode('2027', SeasonMode.splitYear), false);
      expect(SeasonService.matchesMode('newbs', SeasonMode.splitYear), false);
    });

    test('calendar year wants a plain year', () {
      expect(SeasonService.matchesMode('2027', SeasonMode.calendarYear), true);
      expect(
        SeasonService.matchesMode('2026/2027', SeasonMode.calendarYear),
        false,
      );
    });
  });

  group('plan', () {
    test('creates missing seasons, including today, and tags every event', () {
      final SeasonAssignmentPlan plan = SeasonService.plan(
        mode: SeasonMode.splitYear,
        seasons: const [],
        events: [
          event('a', '2025-11-10T20:00:00.000'),
          event('b', '2026-03-02T20:00:00.000'),
          event('c', '2026-10-05T20:00:00.000'),
        ],
        today: DateTime(2026, 11, 3),
      );
      expect(plan.assignments, {
        'a': 'auto-2025-2026',
        'b': 'auto-2025-2026',
        'c': 'auto-2026-2027',
      });
      expect(plan.seasons.map((s) => s.title), ['2025/2026', '2026/2027']);
      expect(plan.activeSeasonId, 'auto-2026-2027');
    });

    test('creates the season for today even with no events', () {
      final SeasonAssignmentPlan plan = SeasonService.plan(
        mode: SeasonMode.calendarYear,
        seasons: const [],
        events: const [],
        today: DateTime(2026, 11, 3),
      );
      expect(plan.seasons.map((s) => s.title), ['2026']);
      expect(plan.activeSeasonId, 'auto-2026');
    });

    test('reuses a season with the same title instead of duplicating it', () {
      final SeasonAssignmentPlan plan = SeasonService.plan(
        mode: SeasonMode.splitYear,
        seasons: const [LeagueSeason(id: 'x1', title: '2025/2026')],
        events: [event('a', '2025-11-10T20:00:00.000')],
        today: DateTime(2025, 12, 1),
      );
      expect(plan.assignments, {'a': 'x1'});
      expect(plan.createdSeasons, isEmpty);
    });

    test('drops seasons that do not match and moves their events', () {
      final SeasonAssignmentPlan plan = SeasonService.plan(
        mode: SeasonMode.calendarYear,
        seasons: const [
          LeagueSeason(id: 'old', title: '2025/2026'),
          LeagueSeason(id: 'y', title: '2026'),
        ],
        events: [
          event('a', '2026-05-01T20:00:00.000', seasonId: 'old'),
          event('b', '2026-06-01T20:00:00.000', seasonId: 'y'),
          event('c', null, seasonId: 'old'),
          event('d', null, seasonId: 'y'),
        ],
        today: DateTime(2026, 11, 3),
      );
      expect(plan.removedSeasons.map((s) => s.id), ['old']);
      expect(plan.seasons.map((s) => s.id), ['y']);
      // a moves, b is already right, c loses a dropped season, d is left.
      expect(plan.assignments, {'a': 'y', 'c': null});
    });

    test('reassigns events tagged with a different matching season', () {
      final SeasonAssignmentPlan plan = SeasonService.plan(
        mode: SeasonMode.calendarYear,
        seasons: const [
          LeagueSeason(id: 'y25', title: '2025'),
          LeagueSeason(id: 'y26', title: '2026'),
        ],
        events: [event('a', '2026-05-01T20:00:00.000', seasonId: 'y25')],
        today: DateTime(2026, 11, 3),
      );
      expect(plan.assignments, {'a': 'y26'});
      expect(plan.removedSeasons, isEmpty);
    });

    test('does nothing in manual mode', () {
      final SeasonAssignmentPlan plan = SeasonService.plan(
        mode: SeasonMode.manual,
        seasons: const [],
        events: [event('a', '2026-05-01T20:00:00.000')],
      );
      expect(plan.isEmpty, true);
    });
  });

  group('season pickers', () {
    const LeagueSeason a = LeagueSeason(
      id: 'auto-2026-2027',
      title: '2026/2027',
    );
    const LeagueSeason b = LeagueSeason(
      id: 'auto-2025-2026',
      title: '2025/2026',
    );

    test('distinctById keeps the first of a repeated id', () {
      final List<LeagueSeason> out = SeasonService.distinctById(const [
        a,
        b,
        LeagueSeason(id: 'auto-2026-2027', title: 'duplicate'),
      ]);
      expect(out.map((s) => s.title), ['2026/2027', '2025/2026']);
    });

    test('selectableId keeps a season that is still there', () {
      expect(
        SeasonService.selectableId(b.id, const [a, b], fallbackId: a.id),
        b.id,
      );
    });

    test('selectableId falls back when the season is gone', () {
      expect(
        SeasonService.selectableId('auto-2024-2025', const [
          a,
          b,
        ], fallbackId: a.id),
        a.id,
      );
    });

    test('selectableId gives none when the fallback is gone too', () {
      expect(
        SeasonService.selectableId('auto-2024-2025', const [
          b,
        ], fallbackId: a.id),
        isNull,
      );
    });
  });
}
