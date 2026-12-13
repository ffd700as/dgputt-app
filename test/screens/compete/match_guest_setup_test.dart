import 'package:dgputt/screens/compete/matches/match_guest_setup.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  /// The characters Realtime Database refuses in a key. A guest uid becomes a
  /// path segment, so none of these may survive into one.
  const forbidden = ['.', r'$', '#', '[', ']', '/'];

  group('MatchGuestSetup.uidFor', () {
    test('keeps the uid every already-working name has always had', () {
      // Backward compatibility is the point: these resolve stored matches, so
      // the scheme may not drift for names that were fine before.
      expect(MatchGuestSetup.uidFor('Sam'), 'dummy_sam');
      expect(MatchGuestSetup.uidFor('Bob Smith'), 'dummy_bob_smith');
      expect(MatchGuestSetup.uidFor('  Sam  '), 'dummy_sam');
    });

    test('replaces the characters a database key cannot hold', () {
      // "Bob Jr." used to make the write throw outright.
      expect(MatchGuestSetup.uidFor('Bob Jr.'), 'dummy_bob_jr_');
      // A slash used to write to a deeper path instead of failing.
      expect(MatchGuestSetup.uidFor('A/B'), 'dummy_a_b');
      expect(MatchGuestSetup.uidFor(r'A$B'), 'dummy_a_b');
      expect(MatchGuestSetup.uidFor('A#1'), 'dummy_a_1');
      expect(MatchGuestSetup.uidFor('A[1]'), 'dummy_a_1_');
    });

    test('no forbidden character survives, whatever the name', () {
      const names = [
        'Bob Jr.',
        'A/B',
        r'$$$',
        'a.b.c',
        '#1 [Sam]',
        'Ann-Marie O\'Brien',
        'tab\there',
      ];
      for (final name in names) {
        final uid = MatchGuestSetup.uidFor(name);
        for (final char in forbidden) {
          expect(
            uid.contains(char),
            isFalse,
            reason: '"$name" produced "$uid", which still holds "$char"',
          );
        }
      }
    });

    test('leaves non-ASCII names alone - they are legal keys', () {
      // Whitelisting ASCII would flatten these; the database has no objection
      // to them, so neither does this.
      expect(MatchGuestSetup.uidFor('Bjørn'), 'dummy_bjørn');
      expect(MatchGuestSetup.uidFor('Åse Lie'), 'dummy_åse_lie');
    });

    test('a name of nothing but forbidden characters still names a guest', () {
      expect(MatchGuestSetup.uidFor('...'), 'dummy____');
      expect(MatchGuestSetup.uidFor(''), 'dummy_guest');
      expect(MatchGuestSetup.uidFor('   '), 'dummy_guest');
    });

    test('the uid is always recognisable as a guest', () {
      // Every caller tells guests from real accounts by this prefix.
      for (final name in ['Sam', 'Bob Jr.', '', 'Bjørn']) {
        expect(MatchGuestSetup.uidFor(name).startsWith('dummy_'), isTrue);
      }
    });

    test('the instance getter agrees with the static', () {
      const setup = MatchGuestSetup(guestName: 'Bob Jr.');
      expect(setup.guestUid, MatchGuestSetup.uidFor('Bob Jr.'));
    });
  });
}
