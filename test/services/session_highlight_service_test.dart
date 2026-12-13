import 'package:dgputt/services/data/session_highlight_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final service = SessionHighlightService();

  // Fixed reference date so the year/month nodes are deterministic.
  final date = DateTime(2026, 8, 1);
  const year = '2026';
  const month = '8';

  /// Build a `_totalStats/user/{uid}`-shaped stats map for a single game key,
  /// with optional all-time / year / month per-game nodes.
  Map<String, dynamic> stats({
    required String statsKey,
    Map<String, dynamic>? allTime,
    Map<String, dynamic>? yearNode,
    Map<String, dynamic>? monthNode,
  }) {
    return {
      if (allTime != null) 'statsPerGame': {statsKey: allTime},
      if (yearNode != null)
        year: {
          'statsPerGame': {statsKey: yearNode},
          if (monthNode != null)
            month: {
              'statsPerGame': {statsKey: monthNode},
            },
        },
      if (yearNode == null && monthNode != null)
        year: {
          month: {
            'statsPerGame': {statsKey: monthNode},
          },
        },
    };
  }

  String describe(
    Map? s, {
    String game = 'twenty',
    String statsKey = 'twenty',
    required int value,
    bool flawless = false,
    String gameName = 'Twenty',
  }) {
    return service.describe(
      stats: s,
      game: game,
      statsKey: statsKey,
      value: value,
      flawless: flawless,
      date: date,
      gameName: gameName,
    );
  }

  group('SessionHighlightService.describe - personal best', () {
    test('higher-is-better: beating the all-time PB wins', () {
      final s = stats(statsKey: 'twenty', allTime: {'pb': 15, 'rounds': 5});
      expect(describe(s, value: 20), 'PERSONAL BEST');
    });

    test('lower-is-better: a lower result beats the PB', () {
      final s = stats(statsKey: 'hundred', allTime: {'pb': 50, 'rounds': 5});
      expect(
        describe(s, game: 'hundred', statsKey: 'hundred', value: 45),
        'PERSONAL BEST',
      );
    });

    test('lower-is-better: a higher result is NOT a personal best', () {
      final s = stats(statsKey: 'hundred', allTime: {'pb': 50, 'rounds': 5});
      expect(
        describe(s, game: 'hundred', statsKey: 'hundred', value: 55),
        isNot('PERSONAL BEST'),
      );
    });

    test('a first-ever session (no stored PB) is not announced as a PB', () {
      final s = stats(statsKey: 'twenty', allTime: {'rounds': 0});
      expect(describe(s, value: 20), isNot('PERSONAL BEST'));
    });
  });

  group('SessionHighlightService.describe - ladder priority', () {
    test('a round-count milestone outranks a flawless round', () {
      // rounds+1 == 100, and PB is high so this isn't a PB.
      final s = stats(statsKey: 'twenty', allTime: {'pb': 100, 'rounds': 99});
      expect(describe(s, value: 20, flawless: true), 'Twenty ROUND #100');
    });

    test('milestone is formatted with thousands separators', () {
      final s = stats(statsKey: 'twenty', allTime: {'pb': 100, 'rounds': 999});
      expect(describe(s, value: 20), 'Twenty ROUND #1,000');
    });

    test('flawless wins when no PB/milestone fired', () {
      final s = stats(statsKey: 'twenty', allTime: {'pb': 100, 'rounds': 5});
      expect(describe(s, value: 20, flawless: true), 'FLAWLESS');
    });

    test('tying the all-time best', () {
      final s = stats(statsKey: 'twenty', allTime: {'pb': 20, 'rounds': 5});
      expect(describe(s, value: 20), 'TIED MY BEST');
    });

    test('best this year (year beats, all-time does not)', () {
      final s = stats(
        statsKey: 'twenty',
        allTime: {'pb': 30, 'rounds': 5},
        yearNode: {'pb': 20, 'rounds': 3},
      );
      expect(describe(s, value: 25), 'BEST THIS YEAR');
    });

    test('best this month (month beats, year does not)', () {
      final s = stats(
        statsKey: 'twenty',
        allTime: {'pb': 30, 'rounds': 5},
        yearNode: {'pb': 30, 'rounds': 3},
        monthNode: {'pb': 20, 'rounds': 2},
      );
      expect(describe(s, value: 25), 'BEST THIS MONTH');
    });

    test('a period\'s first-ever round never claims best-this-year', () {
      // No rounds recorded yet this year - 'pb' would only be non-null once
      // updateStats.js writes it after this round saves, but guard on
      // 'rounds' too rather than trusting an absent pb alone.
      final s = stats(
        statsKey: 'twenty',
        allTime: {'pb': 30, 'rounds': 5},
        yearNode: {'pb': 20, 'rounds': 0},
      );
      expect(describe(s, value: 25), isNot('BEST THIS YEAR'));
    });

    test('a period\'s first-ever round never claims best-this-month', () {
      final s = stats(
        statsKey: 'twenty',
        allTime: {'pb': 30, 'rounds': 5},
        yearNode: {'pb': 30, 'rounds': 3},
        monthNode: {'pb': 20, 'rounds': 0},
      );
      expect(describe(s, value: 25), isNot('BEST THIS MONTH'));
    });

    test('above my all-time average', () {
      final s = stats(
        statsKey: 'twenty',
        allTime: {'pb': 100, 'rounds': 10, 'score': 100}, // avg 10
      );
      expect(describe(s, value: 15), 'ABOVE MY AVERAGE');
    });

    test('lower-is-better respects average direction', () {
      final s = stats(
        statsKey: 'hundred',
        allTime: {'pb': 1, 'rounds': 10, 'score': 200}, // avg 20
      );
      expect(
        describe(s, game: 'hundred', statsKey: 'hundred', value: 15),
        'ABOVE MY AVERAGE',
      );
    });

    test('evergreen fallback when nothing higher fires', () {
      final s = stats(
        statsKey: 'twenty',
        allTime: {'pb': 100, 'rounds': 10, 'score': 200}, // avg 20
      );
      expect(describe(s, value: 5), SessionHighlightService.fallback);
    });
  });

  group('SessionHighlightService.describe - malformed input', () {
    test('null stats falls back gracefully', () {
      expect(describe(null, value: 20), SessionHighlightService.fallback);
    });

    test('wrong-typed nodes fall back instead of throwing', () {
      final s = {'statsPerGame': 'not-a-map'};
      expect(describe(s, value: 20), SessionHighlightService.fallback);
    });

    test('non-numeric pb is ignored', () {
      final s = stats(statsKey: 'twenty', allTime: {'pb': 'oops', 'rounds': 0});
      expect(describe(s, value: 20), isNot('PERSONAL BEST'));
    });
  });
}
