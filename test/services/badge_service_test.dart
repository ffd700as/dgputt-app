import 'package:dgputt/models/game_identity.dart';
import 'package:dgputt/services/data/badge_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const service = BadgeService();

  Map<String, dynamic> stats({
    int? putts,
    Map<String, Map<String, dynamic>>? perGame,
  }) => {
    if (putts != null) 'putts': putts,
    if (perGame != null) 'statsPerGame': perGame,
  };

  PlayerBadge gameBadge(String key, Map? source) =>
      service.forGame(GameIdentity.forKey(key)!, source);

  group('career badge', () {
    test('starts at level 0 with nothing counted', () {
      final badge = service.career(null);
      expect(badge.progress.level, 0);
      expect(badge.progress.started, isFalse);
      expect(badge.progress.earned, isFalse);
      expect(badge.progress.nextLevelAt, 100);
      expect(badge.unit, BadgeUnit.putts);
    });

    test('climbs a level per putt milestone passed', () {
      expect(service.career(stats(putts: 99)).progress.level, 0);
      expect(service.career(stats(putts: 100)).progress.level, 1);
      expect(service.career(stats(putts: 24180)).progress.level, 6);
      expect(service.career(stats(putts: 999999)).progress.level, 8);
    });

    test('tops out at the last milestone, with nothing left to reach', () {
      final badge = service.career(stats(putts: 10000000));
      expect(badge.progress.level, 10);
      expect(badge.progress.maxLevel, 10);
      expect(badge.progress.mastered, isTrue);
      expect(badge.progress.toNext, isNull);
      expect(badge.progress.progress, 1);
    });

    test('reports how far through the current level it is', () {
      // 1500 putts sits a quarter of the way from 1000 to 2000.
      final badge = service.career(stats(putts: 1500));
      expect(badge.progress.level, 3);
      expect(badge.progress.toNext, 500);
      expect(badge.progress.progress, closeTo(0.5, 1e-9));
    });
  });

  group('game badges', () {
    test('sums every setup of a game, mode letters included', () {
      final source = stats(
        perGame: {
          'survival3r': {'rounds': 12},
          'survival2s': {'rounds': 7},
          'survival1': {'rounds': 30},
          'twenty3': {'rounds': 500},
        },
      );
      final badge = gameBadge('survival', source);
      expect(badge.progress.value, 49);
      expect(badge.progress.level, 1);
      expect(badge.unit, BadgeUnit.rounds);
    });

    test('counts cornhole rounds stored under its former name', () {
      final source = stats(
        perGame: {
          'cornhole0': {'rounds': 20},
          'charlotte': {'rounds': 35},
        },
      );
      expect(gameBadge('cornhole', source).progress.value, 55);
    });

    test('keeps jyly and jyly long on ladders of their own', () {
      final source = stats(
        perGame: {
          'jyly': {'rounds': 40},
          'jylylong': {'rounds': 12},
        },
      );
      expect(gameBadge('jyly', source).progress.value, 40);
      expect(gameBadge('jylylong', source).progress.value, 12);
    });

    test('a game never played is listed, unstarted', () {
      final badge = gameBadge('streak', stats(perGame: {}));
      expect(badge.progress.value, 0);
      expect(badge.progress.started, isFalse);
      expect(badge.progress.level, 0);
    });

    test('rounds short of the first threshold are not a level yet', () {
      // Nine rounds of twenty is progress, but the badge is not earned until
      // ten - grey, unshareable, and counting toward level 1.
      final badge = gameBadge(
        'twenty',
        stats(
          perGame: {
            'twenty3': {'rounds': 9},
          },
        ),
      );
      expect(badge.progress.started, isTrue);
      expect(badge.progress.earned, isFalse);
      expect(badge.progress.level, 0);
      expect(badge.progress.toNext, 1);
    });

    test('offers a badge for every game, in the games list order', () {
      final badges = service.games(null);
      expect(badges.length, GameIdentity.all.length);
      expect(badges.map((badge) => badge.label).take(3), [
        'Stormputt',
        'Twenty',
        'Fifty',
      ]);
      expect(badges.every((badge) => badge.game != null), isTrue);
    });

    test('matches the level the post-round summary gives the same rounds', () {
      // Both read one ladder: 50 rounds is level 2 in the summary too.
      final badge = gameBadge(
        'twenty',
        stats(
          perGame: {
            'twenty3': {'rounds': 30},
            'twenty7': {'rounds': 20},
          },
        ),
      );
      expect(badge.progress.level, 2);
      expect(badge.progress.nextLevelAt, 100);
    });
  });
}
