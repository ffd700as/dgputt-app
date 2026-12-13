import 'package:flutter_test/flutter_test.dart';
import 'package:dgputt/models/game.dart';

void main() {
  group('gameTypeFromKey', () {
    test('maps standard game keys to correct enum', () {
      expect(gameTypeFromKey('stormputt'), GameType.stormputt);
      expect(gameTypeFromKey('twenty'), GameType.twenty);
      expect(gameTypeFromKey('fifty'), GameType.fifty);
      expect(gameTypeFromKey('hundred'), GameType.hundred);
      expect(gameTypeFromKey('survival'), GameType.survival);
      expect(gameTypeFromKey('runsjo'), GameType.runsjo);
      expect(gameTypeFromKey('froysa'), GameType.froysa);
      expect(gameTypeFromKey('shuffle'), GameType.shuffle);
      expect(gameTypeFromKey('jyly'), GameType.jyly);
      expect(gameTypeFromKey('jylylong'), GameType.jylylong);
      expect(gameTypeFromKey('cornhole'), GameType.cornhole);
    });

    test('maps variant suffixed keys (e.g. shuffle03, runsjo4)', () {
      expect(gameTypeFromKey('shuffle03'), GameType.shuffle);
      expect(gameTypeFromKey('runsjo4'), GameType.runsjo);
      expect(gameTypeFromKey('twenty6'), GameType.twenty);
      expect(gameTypeFromKey('survival2s'), GameType.survival);
    });

    test('maps legacy charlotte key to cornhole', () {
      expect(gameTypeFromKey('charlotte'), GameType.cornhole);
    });

    test('is case-insensitive', () {
      expect(gameTypeFromKey('STORMPUTT'), GameType.stormputt);
      expect(gameTypeFromKey('Jyly'), GameType.jyly);
    });

    test('returns null for unknown keys', () {
      expect(gameTypeFromKey('unknown'), isNull);
      expect(gameTypeFromKey(''), isNull);
    });
  });

  group('GameType extensions', () {
    test('key returns the enum name', () {
      expect(GameType.stormputt.key, 'stormputt');
      expect(GameType.cornhole.key, 'cornhole');
    });

    test('label returns human-readable names', () {
      expect(GameType.stormputt.label, 'StormPutt');
      expect(GameType.runsjo.label, 'Runsjø');
      expect(GameType.froysa.label, 'Frøysa');
      expect(GameType.jylylong.label, 'Jyly long');
    });

    test('survival has 5 variants', () {
      expect(GameType.survival.variants, ['2s', '3s', '2r', '4r', '6r']);
    });

    test('shuffle has 9 numeric variants', () {
      expect(GameType.shuffle.variants, hasLength(9));
      expect(GameType.shuffle.variants.first, '0');
      expect(GameType.shuffle.variants.last, '8');
    });

    test('stormputt has no variants', () {
      expect(GameType.stormputt.variants, isEmpty);
    });
  });
}
