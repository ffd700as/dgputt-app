import 'package:dgputt/utils/stats_keys.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('statsKeyIsVariantOf', () {
    test('matches the bare stem', () {
      expect(statsKeyIsVariantOf('froysa', 'froysa'), isTrue);
    });

    test('matches the setup suffixes the games actually write', () {
      expect(statsKeyIsVariantOf('twenty3', 'twenty'), isTrue);
      expect(statsKeyIsVariantOf('shuffle018', 'shuffle'), isTrue);
      expect(statsKeyIsVariantOf('runsjo4', 'runsjo'), isTrue);
      expect(statsKeyIsVariantOf('cornhole0', 'cornhole'), isTrue);
      expect(statsKeyIsVariantOf('stormputt18', 'stormputt'), isTrue);
    });

    test('matches a suffix that carries letters after its digits', () {
      // Survival's mode letter and aim's distance range - both are setups of
      // their game, not games of their own.
      expect(statsKeyIsVariantOf('survival3r', 'survival'), isTrue);
      expect(statsKeyIsVariantOf('survival2s', 'survival'), isTrue);
      expect(statsKeyIsVariantOf('aim3x7', 'aim'), isTrue);
    });

    test('does not match a different game that starts the same way', () {
      expect(statsKeyIsVariantOf('jylylong', 'jyly'), isFalse);
    });

    test('does not match an unrelated key', () {
      expect(statsKeyIsVariantOf('twenty3', 'fifty'), isFalse);
    });
  });

  group('statsKeyIsVariantOfAny', () {
    test('accepts a game spelled more than one way', () {
      const cornhole = ['cornhole', 'charlotte'];
      expect(statsKeyIsVariantOfAny('cornhole2', cornhole), isTrue);
      expect(statsKeyIsVariantOfAny('charlotte', cornhole), isTrue);
      expect(statsKeyIsVariantOfAny('twenty3', cornhole), isFalse);
    });
  });
}
