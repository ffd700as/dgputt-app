import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/season_mode.dart';
import 'package:dgputt/services/league/league_transfer_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('planSeasons', () {
    const LeagueSeason src2025 = LeagueSeason(id: 's1', title: 'Spring 2025');
    const LeagueSeason src2026 = LeagueSeason(id: 's2', title: 'Spring 2026');

    test('manual target joins a season with the same title', () {
      final plan = LeagueTransferService.planSeasons(
        events: <String, Map<String, Object?>>{
          'e1': <String, Object?>{'seasonId': 's1'},
        },
        sourceSeasons: const <LeagueSeason>[src2025],
        targetSeasons: const <LeagueSeason>[
          LeagueSeason(id: 't1', title: ' spring 2025 '),
        ],
        targetMode: SeasonMode.manual,
      );
      expect(plan.seasonIdByEvent['e1'], 't1');
      expect(plan.seasonsChanged, isFalse);
    });

    test('manual target gains a season it does not have', () {
      final plan = LeagueTransferService.planSeasons(
        events: <String, Map<String, Object?>>{
          'e1': <String, Object?>{'seasonId': 's2'},
          'e2': <String, Object?>{'seasonId': 's2'},
        },
        sourceSeasons: const <LeagueSeason>[src2025, src2026],
        targetSeasons: const <LeagueSeason>[],
        targetMode: SeasonMode.manual,
      );
      expect(plan.seasonsChanged, isTrue);
      expect(plan.seasons.map((s) => s.title), <String>['Spring 2026']);
      expect(plan.seasonIdByEvent['e1'], 's2');
      expect(plan.seasonIdByEvent['e2'], 's2');
    });

    test('a brought season never reuses an id the target already has', () {
      final plan = LeagueTransferService.planSeasons(
        events: <String, Map<String, Object?>>{
          'e1': <String, Object?>{'seasonId': 's1'},
        },
        sourceSeasons: const <LeagueSeason>[src2025],
        targetSeasons: const <LeagueSeason>[
          LeagueSeason(id: 's1', title: 'Something else'),
        ],
        targetMode: SeasonMode.manual,
      );
      expect(plan.seasons.length, 2);
      expect(plan.seasonIdByEvent['e1'], 's1-moved');
    });

    test('no season, or a dangling one, gets none', () {
      final plan = LeagueTransferService.planSeasons(
        events: <String, Map<String, Object?>>{
          'e1': <String, Object?>{},
          'e2': <String, Object?>{'seasonId': 'gone'},
        },
        sourceSeasons: const <LeagueSeason>[src2025],
        targetSeasons: const <LeagueSeason>[],
        targetMode: SeasonMode.manual,
      );
      expect(plan.seasonIdByEvent['e1'], isNull);
      expect(plan.seasonIdByEvent['e2'], isNull);
      expect(plan.seasonsChanged, isFalse);
    });

    test('automatic target files dated events by date', () {
      final plan = LeagueTransferService.planSeasons(
        events: <String, Map<String, Object?>>{
          'e1': <String, Object?>{'date': '2025-09-10', 'seasonId': 's1'},
          'e2': <String, Object?>{'date': '2026-03-01'},
        },
        sourceSeasons: const <LeagueSeason>[src2025],
        targetSeasons: const <LeagueSeason>[],
        targetMode: SeasonMode.splitYear,
      );
      expect(plan.seasonIdByEvent['e1'], 'auto-2025-2026');
      expect(plan.seasonIdByEvent['e2'], 'auto-2025-2026');
      expect(plan.seasons.map((s) => s.title), <String>['2025/2026']);
    });

    test('automatic target keeps an undated event by season name', () {
      final plan = LeagueTransferService.planSeasons(
        events: <String, Map<String, Object?>>{
          'e1': <String, Object?>{'seasonId': 's1'},
        },
        sourceSeasons: const <LeagueSeason>[src2025],
        targetSeasons: const <LeagueSeason>[],
        targetMode: SeasonMode.calendarYear,
      );
      expect(plan.seasonIdByEvent['e1'], 's1');
    });
  });

  group('sameData', () {
    test('null entries and missing ones are the same', () {
      expect(
        LeagueTransferService.sameData(
          <String, Object?>{'a': 1, 'b': null},
          <Object?, Object?>{'a': 1},
        ),
        isTrue,
      );
    });

    test('a list matches a map keyed by index', () {
      expect(
        LeagueTransferService.sameData(
          <Object?>[null, 'x', 'y'],
          <String, Object?>{'1': 'x', '2': 'y'},
        ),
        isTrue,
      );
    });

    test('a whole double matches an int', () {
      expect(LeagueTransferService.sameData(3.0, 3), isTrue);
    });

    test('a changed nested value is caught', () {
      expect(
        LeagueTransferService.sameData(
          <String, Object?>{
            '_players': <String, Object?>{
              'u1': <String, Object?>{
                'rounds': <Object?>[
                  <String, Object?>{'putts': 12},
                ],
              },
            },
          },
          <String, Object?>{
            '_players': <String, Object?>{
              'u1': <String, Object?>{
                'rounds': <Object?>[
                  <String, Object?>{'putts': 11},
                ],
              },
            },
          },
        ),
        isFalse,
      );
    });

    test('a missing child is caught', () {
      expect(
        LeagueTransferService.sameData(
          <String, Object?>{'a': 1, 'b': 2},
          <String, Object?>{'a': 1},
        ),
        isFalse,
      );
    });
  });

  test('adminIdsOf reads lists and maps', () {
    expect(
      LeagueTransferService.adminIdsOf(<Object?>['a', null, 'b']),
      <String>{'a', 'b'},
    );
    expect(
      LeagueTransferService.adminIdsOf(<String, Object?>{'0': 'a', '3': 'c'}),
      <String>{'a', 'c'},
    );
    expect(LeagueTransferService.adminIdsOf(null), isEmpty);
  });
}
