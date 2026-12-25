import 'package:dgputt/models/game_identity.dart';
import 'package:dgputt/models/recap.dart';
import 'package:dgputt/models/year_recap.dart';
import 'package:dgputt/services/data/recap_service.dart';
import 'package:dgputt/services/data/year_recap_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  YearRecap build(Map<String, dynamic> totals) =>
      const YearRecapService().build(totals, DateTime(2026));

  /// A year node with putts on [days], a map of month -> day -> putts.
  Map<String, dynamic> year(
    Map<int, Map<int, int>> days, {
    int hits = 0,
    int? putts,
    Map<String, dynamic> games = const {},
    int rounds = 0,
  }) => {
    'putts':
        putts ??
        days.values.expand((d) => d.values).fold<int>(0, (a, b) => a + b),
    'hits': hits,
    'rounds': rounds,
    'statsPerGame': games,
    for (final MapEntry(key: month, value: d) in days.entries)
      '$month': {
        'putts': d.values.fold<int>(0, (a, b) => a + b),
        'hits': month * 10,
        for (final MapEntry(:key, :value) in d.entries)
          '$key': {'putts': value},
      },
  };

  Map<String, dynamic> game(int rounds, int pb) => {'rounds': rounds, 'pb': pb};

  test('only a yearly recap carries the year', () {
    final totals = {
      '2026': year({
        5: {1: 300, 2: 300},
      }, rounds: 4),
    };
    Recap? recap(RecapPeriod period) => const RecapService().buildFor(
      totalUserData: totals,
      dst: const ['4m'],
      date: DateTime(2026, 5),
      period: period,
    );
    expect(recap(RecapPeriod.year)!.year, isNotNull);
    expect(
      const RecapService()
          .buildFor(
            totalUserData: {
              '2026': {
                '5': {'putts': 300, 'rounds': 3},
              },
            },
            dst: const ['4m'],
            date: DateTime(2026, 5),
          )!
          .year,
      isNull,
    );
  });

  test('putts per month, and the top month', () {
    final recap = build({
      '2026': year({
        2: {1: 50},
        5: {1: 80, 2: 40},
      }),
    });
    expect(recap.monthPutts, [0, 50, 0, 0, 120, 0, 0, 0, 0, 0, 0, 0]);
    expect(recap.topMonth, 5);
  });

  test('best hit rate skips months with few putts', () {
    final recap = build({
      '2026': year({
        2: {1: 100},
        5: {1: 100},
        9: {1: 99},
      }),
    });
    expect(recap.bestHitMonth, (month: 5, hitPct: 50.0));
  });

  test('streaks run across months but not into other years', () {
    final recap = build({
      '2025': year({
        12: {30: 10, 31: 10},
      }),
      '2026': year({
        1: {1: 10, 31: 10},
        2: {1: 90, 2: 10, 5: 10},
      }),
    });
    expect(recap.longestStreak, 3);
    expect(recap.dayPutts, hasLength(5));
    expect(recap.biggestDay!.key, DateTime(2026, 2));
    expect(recap.biggestDay!.value, 90);
  });

  test('favorite weekday needs ten days and a clear winner', () {
    // 2026 started on a Thursday; every seventh day from the 6th is a Tuesday.
    final tuesdays = {6: 10, 13: 10, 20: 10, 27: 10};
    expect(
      build({
        '2026': year({1: tuesdays}),
      }).favoriteWeekday,
      isNull,
    );
    expect(
      build({
        '2026': year({
          1: {...tuesdays, 1: 5, 2: 5, 3: 5, 4: 5, 5: 5, 7: 5},
        }),
      }).favoriteWeekday,
      DateTime.tuesday,
    );
    expect(
      build({
        '2026': year({
          1: {for (var day = 1; day <= 14; day++) day: 5},
        }),
      }).favoriteWeekday,
      isNull,
    );
  });

  group('hit rate against the year before', () {
    int? delta(int hits, {int before = 100}) => build({
      '2025': year(const {}, putts: before, hits: before ~/ 2),
      '2026': year(const {}, putts: 1000, hits: hits),
    }).hitPctDelta;

    test('up, down and unchanged', () {
      expect(delta(560), 6);
      expect(delta(470), -3);
      expect(delta(501), isNull);
    });

    test('not against a year with few putts', () {
      expect(delta(560, before: 99), isNull);
    });
  });

  test('adds up the setups of a game, most played first', () {
    final recap = build({
      '2026': year(
        const {},
        rounds: 30,
        games: {
          'jyly': game(8, 500),
          'twenty3': game(6, 10),
          'twenty5': game(9, 11),
          'jylylong': game(2, 300),
          'stations_score0ab': game(3, 9),
        },
      ),
    });
    expect(
      [for (final g in recap.games) (g.game, g.rounds)],
      [
        (GameIdentity.twenty, 15),
        (GameIdentity.jyly, 8),
        (GameIdentity.jylyLong, 2),
      ],
    );
    expect(recap.otherRounds, 5);
  });

  group('bests', () {
    List<(String, String, int, int?)> bests(Map<String, dynamic> totals) => [
      for (final b in build(totals).bests)
        (b.game.key, b.setup, b.score, b.previous),
    ];

    test('only scores that beat every earlier year', () {
      expect(
        bests({
          '2024': year(const {}, games: {'jyly': game(5, 700)}),
          '2025': year(
            const {},
            games: {'jyly': game(5, 650), 'fifty3': game(5, 45)},
          ),
          '2026': year(
            const {},
            games: {
              'jyly': game(5, 742),
              'fifty3': game(9, 45),
              'twenty2': game(9, 18),
            },
          ),
        }),
        [('jyly', '', 742, 700)],
      );
    });

    test('the lowest score wins in Hundred', () {
      Map<String, dynamic> totals(int score) => {
        '2025': year(const {}, games: {'hundred3': game(2, 130)}),
        '2026': year(const {}, games: {'hundred3': game(2, score)}),
      };
      expect(bests(totals(121)), [('hundred', '3', 121, 130)]);
      expect(bests(totals(140)), isEmpty);
    });

    test('a first year lists its best scores, without cornhole', () {
      expect(
        bests({
          '2026': year(
            const {},
            games: {
              'jyly': game(2, 500),
              'fifty3': game(7, 41),
              'cornhole03': game(9, 21),
            },
          ),
        }),
        [('fifty', '3', 41, null), ('jyly', '', 500, null)],
      );
    });
  });

  test('an empty year gives empty pages, not an error', () {
    final recap = build({});
    expect(recap.dayPutts, isEmpty);
    expect(recap.longestStreak, 0);
    expect(recap.biggestDay, isNull);
    expect(recap.hitPct, isNull);
    expect(recap.games, isEmpty);
  });
}
