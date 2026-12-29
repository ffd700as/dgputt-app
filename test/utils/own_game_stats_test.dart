import 'package:dgputt/models/custom_game.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/station_variant.dart';
import 'package:dgputt/services/data/session_highlight_service.dart';
import 'package:dgputt/services/league/stations/stations_stats_round.dart';
import 'package:dgputt/utils/own_game_stats.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final game = CustomGame.draft().withName('Garage').copyWith(id: 'g1');
  final key = StationVariant.gameKeyFor(game.config);

  Map<String, Object?> round(
    String game,
    int score, {
    int month = 12,
    bool incomplete = false,
  }) => {
    'game': game,
    'score': score,
    'hits': score,
    'putts': 5,
    'hitsPerDst': [0, score],
    'puttsPerDst': [0, 5],
    'dateTime': DateTime(2026, month, 5).toIso8601String(),
    if (incomplete) 'tags': [StationsStatsRound.incompleteTag],
  };

  test('adds up rounds, average, best and distances', () {
    final stats = OwnGameStats.of(key, [round(key, 2), round(key, 5)]);
    expect(stats.rounds, 2);
    expect(stats.averageText, '3.5');
    expect(stats.bestText, '5');
    expect(stats.averagePercent, 70);
    expect(stats.bestPercent, 100);
    final distances = stats.perDistance(['4m', '5m', '6m']);
    expect(distances[1].putts, 10);
    expect(distances[1].hitPercentage, 70);
    expect(distances[2].hitPercentage, isNull);
  });

  test('a new setup starts afresh, and the old one keeps its rounds', () {
    final rounds = [round(key, 2), round(key, 5)];
    final changed = game.copyWith(
      config: game.config.copyWith(
        stations: [game.config.stations.single.copyWith(putts: 3)],
      ),
    );
    final newKey = StationVariant.gameKeyFor(changed.config);
    expect(newKey, isNot(key));
    expect(OwnGameStats.of(newKey, rounds).rounds, 0);

    final back = changed.copyWith(
      config: changed.config.copyWith(stations: game.config.stations),
    );
    expect(StationVariant.gameKeyFor(back.config), key);
    expect(OwnGameStats.of(key, rounds).rounds, 2);
  });

  test('name, icon and totals choice do not start new statistics', () {
    final renamed = game.withName('Basement').copyWith(countInTotals: false);
    expect(StationVariant.gameKeyFor(renamed.config), key);
  });

  test('the lowest gauntlet result is best; incomplete rounds have none', () {
    final gauntlet = '${StationVariant.gameFor(RoundEnd.gauntlet)}0a';
    final stats = OwnGameStats.of(gauntlet, [
      round(gauntlet, 20),
      round(gauntlet, 14),
      round(gauntlet, 3, incomplete: true),
    ]);
    expect(stats.bestText, '14');
    expect(stats.averageText, '17.0');
    expect(stats.rounds, 3);
    expect(stats.unfinished, 1);
  });

  test('times are shown as minutes and seconds', () {
    final time = '${StationVariant.gameFor(RoundEnd.time)}0a';
    final stats = OwnGameStats.of(time, [round(time, 75), round(time, 90)]);
    expect(stats.bestText, '1:15');
    expect(stats.averageText, '1:23');
  });

  group('the badge of a game kept out of the totals', () {
    String badge(String game, List<Map<String, Object?>> rounds, int value) {
      final date = DateTime(2026, 12, 20);
      return SessionHighlightService().describe(
        stats: OwnGameStats.asTotals(game, rounds, date),
        game: game,
        statsKey: game,
        value: value,
        flawless: false,
        date: date,
      );
    }

    test('knows the best score, also of the year and month', () {
      final rounds = [
        {...round(key, 9), 'dateTime': '2025-05-05T12:00:00'},
        round(key, 6, month: 5),
        round(key, 2),
      ];
      expect(badge(key, rounds, 10), 'PERSONAL BEST');
      expect(badge(key, rounds, 9), 'TIED MY BEST');
      expect(badge(key, rounds, 7), 'BEST THIS YEAR');
      expect(badge(key, rounds, 3), 'BEST THIS MONTH');
      expect(badge(key, rounds, 1), SessionHighlightService.fallback);
      expect(badge(key, const [], 9), SessionHighlightService.fallback);
    });

    test('goes by the lowest where that is best', () {
      final gauntlet = '${StationVariant.gameFor(RoundEnd.gauntlet)}0a';
      final rounds = [
        round(gauntlet, 14),
        round(gauntlet, 3, incomplete: true),
      ];
      expect(badge(gauntlet, rounds, 12), 'PERSONAL BEST');
    });
  });

  test('rounds before the period are left out', () {
    final rounds = [round(key, 2, month: 1), round(key, 5)];
    final stats = OwnGameStats.of(key, rounds, since: DateTime(2026, 6));
    expect(stats.rounds, 1);
  });
}
