import 'package:dgputt/services/auth/display_name_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// The same names and keys are checked against functions/helpers/displayNameKey.js
/// and scripts/migrate_user_privacy.py. All three must agree, or a name claimed
/// by one would not be found by the others.
void main() {
  group('DisplayNameService.keyFor', () {
    const Map<String, String> expected = <String, String>{
      'Erlend': 'erlend',
      '  Erlend J. ': 'erlend j%2E',
      'a/b#c': 'a%2Fb%23c',
      '100%': '100%25',
      'Ødegård': 'ødegård',
      'ÆØÅ æøå': 'æøå æøå',
      r'dollar$[x]': 'dollar%24%5Bx%5D',
      'tab\tname': 'tab%09name',
      'ÇÉ ñ': 'çé ñ',
      'x.y.z': 'x%2Ey%2Ez',
    };

    expected.forEach((String name, String key) {
      test('"$name" -> "$key"', () {
        expect(DisplayNameService.keyFor(name), key);
      });
    });

    test('empty and whitespace-only names have no key', () {
      expect(DisplayNameService.keyFor(null), isNull);
      expect(DisplayNameService.keyFor(''), isNull);
      expect(DisplayNameService.keyFor('   '), isNull);
    });

    test('names differing only in case or spacing share a key', () {
      expect(
        DisplayNameService.keyFor(' ERLEND '),
        DisplayNameService.keyFor('erlend'),
      );
    });
  });
}
