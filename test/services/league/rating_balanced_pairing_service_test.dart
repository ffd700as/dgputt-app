import 'dart:math';

import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/services/league/rating_balanced_pairing_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// A field given as uid -> rating, where a null rating is a player who has
/// never been rated.
({List<LeaguePlayer> players, Map<String, int?> ratings}) field(
  Map<String, int?> byUid,
) {
  return (
    players: <LeaguePlayer>[
      for (final String uid in byUid.keys)
        LeaguePlayer(uid: uid, displayName: uid),
    ],
    ratings: byUid,
  );
}

List<List<String>> uidsOf(RatingBalancedDraw draw) {
  return <List<String>>[
    for (final RatingBalancedTeam t in draw.teams)
      <String>[for (final LeaguePlayer m in t.members) m.uid!],
  ];
}

void main() {
  const RatingBalancedPairingService service = RatingBalancedPairingService();

  RatingBalancedDraw drawOf(Map<String, int?> byUid, {int seed = 3}) {
    final f = field(byUid);
    return service.draw(
      players: f.players,
      ratings: f.ratings,
      rng: Random(seed),
    );
  }

  group('how a balanced field pairs up', () {
    test('the best takes the worst, then inwards', () {
      final RatingBalancedDraw draw = drawOf(<String, int?>{
        'a': 1000,
        'b': 900,
        'c': 800,
        'd': 700,
        'e': 600,
        'f': 500,
      });

      expect(uidsOf(draw), <List<String>>[
        <String>['a', 'f'],
        <String>['b', 'e'],
        <String>['c', 'd'],
      ]);
    });

    test('roster order does not decide it, rating does', () {
      final RatingBalancedDraw draw = drawOf(<String, int?>{
        'c': 800,
        'a': 1000,
        'd': 700,
        'b': 900,
      });

      expect(uidsOf(draw), <List<String>>[
        <String>['a', 'd'],
        <String>['b', 'c'],
      ]);
    });

    test('every team carries about the same rating', () {
      final RatingBalancedDraw draw = drawOf(<String, int?>{
        'a': 1000,
        'b': 940,
        'c': 880,
        'd': 820,
        'e': 760,
        'f': 700,
        'g': 640,
        'h': 580,
      });

      const Map<String, int> ratings = <String, int>{
        'a': 1000,
        'b': 940,
        'c': 880,
        'd': 820,
        'e': 760,
        'f': 700,
        'g': 640,
        'h': 580,
      };
      final List<int> totals = <int>[
        for (final RatingBalancedTeam t in draw.teams)
          t.members.fold<int>(0, (sum, m) => sum + ratings[m.uid]!),
      ];

      expect(totals.toSet().length, 1, reason: 'totals: $totals');
    });
  });

  group('the odd player out', () {
    test('the middle of an odd field plays alone', () {
      final RatingBalancedDraw draw = drawOf(<String, int?>{
        'a': 1000,
        'b': 900,
        'c': 800,
        'd': 700,
        'e': 600,
      });

      expect(uidsOf(draw), <List<String>>[
        <String>['a', 'e'],
        <String>['b', 'd'],
        <String>['c'],
      ]);
      expect(draw.teams.last.isSolo, isTrue);
    });

    test('a single player is a team of one', () {
      final RatingBalancedDraw draw = drawOf(<String, int?>{'a': 900});

      expect(uidsOf(draw), <List<String>>[
        <String>['a'],
      ]);
    });

    test('an empty field draws nothing', () {
      final RatingBalancedDraw draw = drawOf(const <String, int?>{});

      expect(draw.teams, isEmpty);
      expect(draw.ratedCount, 0);
      expect(draw.unratedCount, 0);
    });
  });

  group('players with no rating yet', () {
    test('they sort below every rated player, so the best takes one', () {
      final RatingBalancedDraw draw = drawOf(<String, int?>{
        'a': 1000,
        'b': 900,
        'unrated1': null,
        'unrated2': null,
      });

      expect(draw.ratedCount, 2);
      expect(draw.unratedCount, 2);
      expect(uidsOf(draw).first.first, 'a');
      expect(uidsOf(draw).first.last, startsWith('unrated'));
      expect(uidsOf(draw).last.first, 'b');
      expect(uidsOf(draw).last.last, startsWith('unrated'));
    });

    test('a uid the ratings map never mentions counts as unrated', () {
      final f = field(<String, int?>{'a': 1000, 'b': 900});
      final RatingBalancedDraw draw = service.draw(
        players: <LeaguePlayer>[
          ...f.players,
          LeaguePlayer(uid: 'stranger', displayName: 'stranger'),
        ],
        ratings: <String, int?>{'a': 1000, 'b': 900},
        rng: Random(1),
      );

      expect(draw.unratedCount, 1);
      expect(uidsOf(draw), <List<String>>[
        <String>['a', 'stranger'],
        <String>['b'],
      ]);
    });

    test('a field with no ratings at all comes out shuffled, not in order', () {
      final Map<String, int?> byUid = <String, int?>{
        for (int i = 0; i < 12; i++) 'p$i': null,
      };
      final List<String> inOrder = byUid.keys.toList();

      // Two seeds cannot both reproduce roster order unless nothing shuffles.
      final List<List<String>> first = uidsOf(drawOf(byUid, seed: 1));
      final List<List<String>> second = uidsOf(drawOf(byUid, seed: 2));

      expect(first, isNot(second));
      expect(
        first.expand((t) => t).toSet(),
        inOrder.toSet(),
        reason: 'everyone is still drawn exactly once',
      );
    });

    test('players without a uid are left out of the draw', () {
      final RatingBalancedDraw draw = service.draw(
        players: <LeaguePlayer>[
          LeaguePlayer(uid: 'a', displayName: 'a'),
          LeaguePlayer(displayName: 'ghost'),
          LeaguePlayer(uid: 'b', displayName: 'b'),
        ],
        ratings: <String, int?>{'a': 1000, 'b': 900},
        rng: Random(1),
      );

      expect(uidsOf(draw), <List<String>>[
        <String>['a', 'b'],
      ]);
    });
  });
}
