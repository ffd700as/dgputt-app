import 'package:dgputt/providers/league/active_league/leaderboard_provider.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> row(
  String uid, {
  int points = 0,
  int matchWins = 0,
  double? hitPct,
}) => {'uid': uid, 'points': points, 'matchWins': matchWins, 'hitPct': hitPct};

List<String> order(List<Map<String, dynamic>> rows) =>
    rows.map((r) => r['uid'] as String).toList();

void main() {
  bestEvents();
  group('cornhole scores ranking', () {
    test('ranks on match wins before points', () {
      final rows = [
        row('a', points: 24, matchWins: 2, hitPct: 90),
        row('b', points: 10, matchWins: 5, hitPct: 40),
      ];
      LeaderboardProvider.rankStandings(rows, byMatchWins: true);
      expect(order(rows), ['b', 'a']);
    });

    test('breaks a wins tie on hit%', () {
      final rows = [
        row('a', matchWins: 4, hitPct: 50),
        row('b', matchWins: 4, hitPct: 65),
        row('c', matchWins: 4),
      ];
      LeaderboardProvider.rankStandings(rows, byMatchWins: true);
      expect(order(rows), ['b', 'a', 'c']);
      expect(rows.map((r) => r['pos']), [1, 2, 3]);
    });

    test('players level on wins and hit% share a position', () {
      final rows = [
        row('a', matchWins: 3, hitPct: 60),
        row('b', matchWins: 3, hitPct: 60),
        row('c', matchWins: 1, hitPct: 90),
      ];
      LeaderboardProvider.rankStandings(rows, byMatchWins: true);
      expect(rows.map((r) => r['pos']), [1, 1, 3]);
    });
  });

  group('standings ranking', () {
    test('still ranks on points, then hit%', () {
      final rows = [
        row('a', points: 10, matchWins: 9, hitPct: 90),
        row('b', points: 12, matchWins: 1, hitPct: 10),
        row('c', points: 10, matchWins: 0, hitPct: 95),
      ];
      LeaderboardProvider.rankStandings(rows, byMatchWins: false);
      expect(order(rows), ['b', 'c', 'a']);
    });
  });
}

void bestEvents() {
  group('standings with valid events', () {
    test('keeps only the best events', () {
      expect(LeaderboardProvider.bestEventsTotal([12, 2, 10, 5], 2), 22);
    });

    test('a player with fewer events than the count keeps them all', () {
      expect(LeaderboardProvider.bestEventsTotal([8, 3], 5), 11);
    });
  });
}
