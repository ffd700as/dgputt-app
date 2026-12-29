import 'package:dgputt/models/profile_data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('uses the login for a name and date the profile lacks', () {
    final created = DateTime(2025, 3, 4);
    for (final Object? user in [
      null,
      {
        'favouriteLeagues': {'a': 'a'},
      },
      {'displayName': ' '},
    ]) {
      final data = ProfileData.fromJson(
        user,
        null,
        loginName: 'Nose',
        loginCreated: created,
      );
      expect(data.displayName, 'Nose');
      expect(data.memberSince, created);
    }
  });

  test('a favourite putter needs both an id and a name', () {
    FavouritePutter? read(Object? node) =>
        ProfileData.fromJson({'favouritePutter': node}, null).favouritePutter;
    expect(
      read({'id': 'p1', 'name': 'Luna Jawbreaker'})?.name,
      'Luna Jawbreaker',
    );
    expect(read({'id': 'p1'}), isNull);
    expect(read('Luna'), isNull);
    expect(read(null), isNull);
  });

  test('the stored profile wins over the login', () {
    final data = ProfileData.fromJson(
      {
        'displayName': 'Noes',
        'created': '2024-01-02T00:00:00.000',
        'country': 'Norway',
      },
      null,
      loginName: 'Old',
      loginCreated: DateTime(2020),
    );
    expect(data.displayName, 'Noes');
    expect(data.memberSince, DateTime(2024, 1, 2));
    expect(data.country, 'Norway');
  });

  test('stats show even when the profile has no created date', () {
    final data = ProfileData.fromJson(
      {'displayName': 'Nose'},
      {
        'putts': 200,
        'hits': 150,
        'rounds': 5,
        'advancedGameStats': {
          'jyly': {'liveRating': 510},
        },
      },
    );
    expect(data.totalRounds, 5);
    expect(data.hitPercentage, 75);
    expect(data.jylyRating, 510);
  });

  test('no stats means zeroes, never the last user\'s or NaN', () {
    final data = ProfileData.fromJson({'displayName': 'Nose'}, null);
    expect(data.jylyRating, 0);
    expect(data.hitPercentage, 0);
    expect(data.routine, isEmpty);
  });
}
