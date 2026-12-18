import 'package:dgputt/models/game.dart';
import 'package:dgputt/models/game_identity.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GameIdentity', () {
    test('covers every game exactly once', () {
      final types = GameIdentity.all.map((identity) => identity.type).toList();
      expect(types.toSet(), GameType.values.toSet());
      expect(types.length, GameType.values.length);
    });

    test('resolves a game from its key', () {
      expect(GameIdentity.forKey('stormputt'), GameIdentity.stormputt);
      expect(GameIdentity.forKey('froysa'), GameIdentity.froysa);
      expect(GameIdentity.forKey('cornhole'), GameIdentity.cornhole);
    });

    test('resolves the per-distance variants to the game itself', () {
      expect(GameIdentity.forKey('twenty6'), GameIdentity.twenty);
      expect(GameIdentity.forKey('fifty8'), GameIdentity.fifty);
    });

    test('keeps jyly and jyly long apart', () {
      expect(GameIdentity.forKey('jyly'), GameIdentity.jyly);
      expect(GameIdentity.forKey('jylylong'), GameIdentity.jylyLong);
      expect(GameIdentity.jyly.name, isNot(GameIdentity.jylyLong.name));
    });

    test('every key round-trips to its own identity', () {
      for (final identity in GameIdentity.all) {
        expect(
          GameIdentity.forKey(identity.key),
          identity,
          reason: identity.key,
        );
      }
    });

    test('names a game for the player, never by its key', () {
      for (final identity in GameIdentity.all) {
        expect(identity.name, isNotEmpty);
        expect(identity.name, isNot(identity.key), reason: identity.key);
      }
    });

    test('falls back rather than throwing on something that names no game', () {
      expect(GameIdentity.forKey('not-a-game'), isNull);
      expect(GameIdentity.iconForKey('not-a-game'), Icons.sports_golf);
    });
  });
}
