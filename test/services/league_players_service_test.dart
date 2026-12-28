import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/league_player_rating.dart';
import 'package:dgputt/services/league/league_players_service.dart';
import 'package:flutter_test/flutter_test.dart';

LeaguePlayerRating player(String uid, {int? rating, int matches = 0}) =>
    LeaguePlayerRating(
      uid: uid,
      displayName: uid,
      rating: rating,
      ratedMatches: matches,
    );

LeagueEvent event(String id, Map<String, dynamic> players, {String? season}) =>
    LeagueEvent(id: id, seasonId: season, players: players);

List<String> order(List<LeaguePlayerRating> rows) =>
    rows.map((r) => r.uid).toList();

void main() {
  group('rank', () {
    test('lists the highest rating first', () {
      final ranked = LeaguePlayersService.rank([
        player('a', rating: 1450),
        player('b', rating: 1620),
        player('c', rating: 1500),
      ]);
      expect(order(ranked), ['b', 'c', 'a']);
    });

    test('on the same rating, more matches comes first', () {
      final ranked = LeaguePlayersService.rank([
        player('a', rating: 1600),
        player('b', rating: 1500, matches: 3),
        player('c', rating: 1500, matches: 9),
        player('d', rating: 1400),
      ]);
      expect(order(ranked), ['a', 'c', 'b', 'd']);
    });

    test('unrated players come last', () {
      final ranked = LeaguePlayersService.rank([
        player('zed'),
        player('a', rating: 1300),
        player('bob'),
      ]);
      expect(order(ranked), ['a', 'bob', 'zed']);
    });

    test('an empty list ranks to an empty list', () {
      expect(LeaguePlayersService.rank(const []), isEmpty);
    });
  });

  group('rated match count', () {
    test('reads ratedMatchesPlayed from the rating node', () {
      final row = LeaguePlayerRating.fromJson('u1', 'Ola', {
        'rating': 1532,
        'ratedMatchesPlayed': 14,
      });
      expect(row.rating, 1532);
      expect(row.ratedMatches, 14);
      expect(row.isRated, isTrue);
    });

    test('a player with no rating node is unrated with zero matches', () {
      final row = LeaguePlayerRating.fromJson('u1', 'Ola', null);
      expect(row.rating, isNull);
      expect(row.ratedMatches, 0);
      expect(row.isRated, isFalse);
    });

    test('a node without a count reads as zero matches', () {
      final row = LeaguePlayerRating.fromJson('u1', 'Ola', {'rating': 1500});
      expect(row.ratedMatches, 0);
    });

    test('ranking keeps each player\'s match count', () {
      final ranked = LeaguePlayersService.rank([
        player('a', rating: 1400, matches: 7),
        player('b', rating: 1700, matches: 21),
      ]);
      expect(ranked.map((r) => r.ratedMatches), [21, 7]);
    });
  });

  group('PDGA number', () {
    LeaguePlayerRating row([Object? pdga]) =>
        LeaguePlayerRating.fromJson('u1', 'Ola', null, pdgaNumber: pdga);

    test('keeps the number, stored as text or not', () {
      expect(row('75412').pdgaNumber, '75412');
      expect(row(75412).pdgaNumber, '75412');
    });

    test('is empty when nothing is set', () {
      expect(row().pdgaNumber, '');
      expect(row('').pdgaNumber, '');
    });

    test('only a number becomes a PDGA number', () {
      expect(row('../search?x=1').pdgaNumber, '');
      expect(row('none').pdgaNumber, '');
    });
  });

  group('active players', () {
    test('only events in the current season count', () {
      final active = LeaguePlayersService.activePlayers([
        event('e1', {'a': {}}, season: 's1'),
        event('e2', {'b': {}}, season: 's2'),
        event('e3', {'c': {}}),
      ], 's1');
      // Untagged events count toward every season, as on the Leaderboard.
      expect(active.keys, unorderedEquals(['a', 'c']));
    });

    test('with no current season every event counts', () {
      final active = LeaguePlayersService.activePlayers([
        event('e1', {'a': {}}, season: 's1'),
        event('e2', {'b': {}}, season: 's2'),
      ], null);
      expect(active.keys, unorderedEquals(['a', 'b']));
    });

    test('dummies, BYEs and blank uids are left out', () {
      final active = LeaguePlayersService.activePlayers([
        event('e1', {
          'a': {'displayName': 'Ann'},
          'dummy_1': {},
          'x': {'isDummy': true},
          'BYE': {},
          ' ': {},
        }),
      ], null);
      expect(active, {'a': 'Ann'});
    });

    test('a player in several events is listed once', () {
      final active = LeaguePlayersService.activePlayers([
        event('e1', {'a': {}}),
        event('e2', {
          'a': {'displayName': 'Ann'},
        }),
      ], null);
      expect(active, {'a': 'Ann'});
    });
  });

  group('current season', () {
    test('is the active season when seasons are on', () {
      final league = LeagueInstance(
        seasonsEnabled: true,
        seasons: const [LeagueSeason(id: 's1', title: '2026')],
        activeSeasonId: 's1',
      );
      expect(LeaguePlayersService.currentSeasonId(league), 's1');
    });

    test('is none when seasons are off', () {
      final league = LeagueInstance(
        seasonsEnabled: false,
        seasons: const [LeagueSeason(id: 's1', title: '2026')],
        activeSeasonId: 's1',
      );
      expect(LeaguePlayersService.currentSeasonId(league), isNull);
    });
  });
}
