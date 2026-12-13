import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The rule guarding a path, as written in `database.rules.json`.
String writeRuleAt(Map<String, dynamic> rules, List<String> path) {
  Object? node = rules['rules'];
  for (final String key in path) {
    expect(node, isA<Map<String, dynamic>>(), reason: 'missing $key in $path');
    node = (node as Map<String, dynamic>)[key];
  }
  expect(node, isA<Map<String, dynamic>>(), reason: 'no node at $path');
  return ((node as Map<String, dynamic>)['.write'] ?? '').toString();
}

const List<String> favouriteLeaguesPath = <String>[
  '_users',
  r'$uid',
  'favouriteLeagues',
  r'$leagueId',
];

const List<String> leagueFavoritesPath = <String>[
  '_leagueFavorites',
  r'$leagueId',
  r'$userId',
];

void main() {
  late Map<String, dynamic> rules;

  setUpAll(() {
    rules =
        jsonDecode(File('database.rules.json').readAsStringSync())
            as Map<String, dynamic>;
  });

  // Regression: both favourite paths used to fall back to a bare
  // `|| !data.exists()`, which let any signed-in client create favourites for
  // any uid, forcing leagues and notification defaults onto strangers.
  group('who may write a favourite', () {
    test('the owner always may', () {
      expect(
        writeRuleAt(rules, favouriteLeaguesPath),
        startsWith(r'auth.uid === $uid'),
      );
      expect(
        writeRuleAt(rules, leagueFavoritesPath),
        startsWith(r'auth.uid === $userId'),
      );
    });

    test('nobody else may touch one that already exists', () {
      for (final List<String> path in <List<String>>[
        favouriteLeaguesPath,
        leagueFavoritesPath,
      ]) {
        // The create-only clause is the only other way in, so an existing
        // follow can never be overwritten or reset by someone else.
        expect(
          writeRuleAt(rules, path),
          contains('!data.exists()'),
          reason: 'cross-user writes must stay create-only on $path',
        );
      }
    });

    test('creating one for another player takes league admin rights', () {
      for (final List<String> path in <List<String>>[
        favouriteLeaguesPath,
        leagueFavoritesPath,
      ]) {
        final String rule = writeRuleAt(rules, path);
        expect(
          rule,
          contains(r"root.child('_leagues').child($leagueId).child('admins')"),
          reason: 'no admin check on $path',
        );
        // admins is an RTDB array, so the check is unrolled over its indices.
        // Anything short of that silently stops recognising later admins.
        for (int i = 0; i < 10; i++) {
          expect(
            rule,
            contains(".child('$i').val() === auth.uid"),
            reason: 'admin index $i is not covered on $path',
          );
        }
      }
    });

    test('no favourite path is writable by just any signed-in client', () {
      for (final List<String> path in <List<String>>[
        favouriteLeaguesPath,
        leagueFavoritesPath,
        <String>['_singleEventFavorites', r'$eventId', r'$userId'],
      ]) {
        final String rule = writeRuleAt(rules, path);
        expect(rule, isNot(contains('auth != null')), reason: 'open on $path');
        expect(rule, isNot('true'), reason: 'open on $path');
      }
    });
  });
}
