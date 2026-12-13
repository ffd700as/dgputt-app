import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/single_event_models.dart';
import 'package:dgputt/services/league/league_activity_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final DateTime now = DateTime(2026, 9, 21, 12);

  LeagueInstance league(String title, {String? country}) =>
      LeagueInstance(title: title, location: country ?? '');

  RankedLeague ranked(
    String title, {
    double? distanceMeters,
    bool inPlayerCountry = false,
    DateTime? date,
  }) {
    final DateTime eventDate = date ?? now.add(const Duration(days: 3));
    return RankedLeague(
      league: league(title),
      event: SingleEventInstance(title: 'Round 1', date: eventDate.toString()),
      date: eventDate,
      distanceMeters: distanceMeters,
      inPlayerCountry: inPlayerCountry,
    );
  }

  List<String> titlesOf(List<RankedLeague> leagues) =>
      leagues.map((l) => l.league.title!).toList();

  group('isActive', () {
    test('an upcoming event makes a league active', () {
      expect(
        LeagueActivityService.isActive(now.add(const Duration(days: 30)), now),
        isTrue,
      );
    });

    test('an event earlier today still counts', () {
      expect(
        LeagueActivityService.isActive(DateTime(2026, 9, 21, 9), now),
        isTrue,
      );
    });

    test('an event inside the window counts', () {
      expect(
        LeagueActivityService.isActive(
          now.subtract(const Duration(days: 59)),
          now,
        ),
        isTrue,
      );
    });

    test('an event past the window does not', () {
      expect(
        LeagueActivityService.isActive(
          now.subtract(const Duration(days: 61)),
          now,
        ),
        isFalse,
      );
    });

    test('a league with no cached event is dormant, not active', () {
      // Every league on production is in this state until its cache is
      // written, so this is the case that decides whether the section is
      // empty or full of leagues that folded years ago.
      expect(LeagueActivityService.isActive(null, now), isFalse);
    });
  });

  group('sortByDistance', () {
    test('measured distance comes first, nearest at the top', () {
      final List<RankedLeague> sorted = LeagueActivityService.sortByDistance([
        ranked('far', distanceMeters: 40000),
        ranked('near', distanceMeters: 1200),
        ranked('middle', distanceMeters: 9000),
      ]);
      expect(titlesOf(sorted), ['near', 'middle', 'far']);
    });

    test(
      'a measured league outranks an unmeasured one in the same country',
      () {
        // A known distance beats a guess, even a well-founded one, and the row
        // shows the distance it was ranked on.
        final List<RankedLeague> sorted = LeagueActivityService.sortByDistance([
          ranked('sameCountry', inPlayerCountry: true),
          ranked('measured', distanceMeters: 250000),
        ]);
        expect(titlesOf(sorted), ['measured', 'sameCountry']);
      },
    );

    test('the player\'s own country comes before the rest of the world', () {
      final List<RankedLeague> sorted = LeagueActivityService.sortByDistance([
        ranked('abroad'),
        ranked('home', inPlayerCountry: true),
      ]);
      expect(titlesOf(sorted), ['home', 'abroad']);
    });

    test('within a band it is alphabetical, ignoring case', () {
      final List<RankedLeague> sorted = LeagueActivityService.sortByDistance([
        ranked('charlie'),
        ranked('Alpha'),
        ranked('bravo'),
      ]);
      expect(titlesOf(sorted), ['Alpha', 'bravo', 'charlie']);
    });

    test('with no position and no country it is plain alphabetical', () {
      // The everyday case for a player who has declined location and never
      // set a country: the list still has to look deliberate.
      final List<RankedLeague> sorted = LeagueActivityService.sortByDistance([
        ranked('Zulu'),
        ranked('Alpha'),
      ]);
      expect(titlesOf(sorted), ['Alpha', 'Zulu']);
    });

    test('does not modify the list it was given', () {
      final List<RankedLeague> input = [
        ranked('second', distanceMeters: 9000),
        ranked('first', distanceMeters: 100),
      ];
      LeagueActivityService.sortByDistance(input);
      expect(titlesOf(input), ['second', 'first']);
    });
  });

  group('RankedLeague.isUpcoming', () {
    test('separates a scheduled league from one living off its last event', () {
      expect(
        ranked('soon', date: now.add(const Duration(days: 2))).isUpcoming(now),
        isTrue,
      );
      expect(
        ranked(
          'recent',
          date: now.subtract(const Duration(days: 10)),
        ).isUpcoming(now),
        isFalse,
      );
    });
  });
}
