import 'package:dgputt/providers/league/active_league/stats_comparison.dart';
import 'package:dgputt/services/league/league_stats_totals_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('compareSuggestions', () {
    Map<String, String> suggest({
      Set<String> candidates = const {'a', 'b', 'c', 'd', 'e'},
      List<Standing> standings = const [
        (uid: 'a', place: 1),
        (uid: 'b', place: 2),
        (uid: 'me', place: 3),
        (uid: 'c', place: 4),
      ],
      Map<String, int> met = const {},
      String? last,
    }) => compareSuggestions(
      candidates: candidates,
      standings: standings,
      me: 'me',
      met: met,
      placeLabel: (p) => '#$p',
      lastCompared: last,
    );

    test('last compared, neighbours, leader and rival, in that order', () {
      final out = suggest(last: 'd', met: {'e': 5, 'c': 4});
      expect(out, {
        'd': 'Last compared',
        'b': 'Just ahead of you, #2',
        'c': 'Just behind you, #4',
        'a': 'Leads the leaderboard',
        'e': 'Met 5 times in Cornhole',
      });
      expect(out.keys, ['d', 'b', 'c', 'a', 'e']);
    });

    test('nobody is suggested twice', () {
      expect(suggest(last: 'b', met: {'b': 9}).values, [
        'Last compared',
        'Just behind you, #4',
        'Leads the leaderboard',
      ]);
    });

    test('skips players there are too few putts from', () {
      expect(suggest(candidates: {'a', 'c'}, last: 'gone'), {
        'a': 'Ahead of you, #1',
        'c': 'Just behind you, #4',
      });
    });

    test('says level when the place is shared', () {
      expect(
        suggest(standings: const [(uid: 'a', place: 1), (uid: 'me', place: 1)]),
        {'a': 'Level with you, #1'},
      );
    });

    test('works without a leaderboard', () {
      expect(suggest(standings: const []), isEmpty);
    });
  });

  group('comparisonSentence', () {
    const labels = [
      '4m', '5m', '6m', '7m', '8m', '9m', //
      '10m', '11m', '12m', '13m', '14m', '15m',
    ];
    PuttTotals putts(Map<int, int> hits, {int of = 100}) => PuttTotals()
      ..add(0, 0, [
        for (final e in hits.entries) (index: e.key, hits: e.value, putts: of),
      ]);
    String? say(
      Map<int, int> mine,
      Map<int, int> theirs, {
      CompareChoice choice = CompareChoice.league,
      int of = 100,
    }) => comparisonSentence(
      putts(mine),
      StatsComparison(
        choice: choice,
        label: 'Marte Lien',
        shortLabel: 'Marte',
        putts: putts(theirs, of: of),
      ),
      labels,
    );
    const me = {1: 90, 2: 80, 3: 70};
    const marte = CompareChoice.player('m');

    test('ahead everywhere, everywhere but one, and nowhere', () {
      expect(
        say(me, {1: 80, 2: 70, 3: 60}),
        'You are ahead of the league from every distance.',
      );
      expect(
        say(me, {1: 80, 2: 70, 3: 75}),
        'You are ahead of the league from every distance except 7m.',
      );
      expect(
        say(me, {1: 95, 2: 85, 3: 75}, choice: marte),
        'Marte is ahead from every distance.',
      );
    });

    test('lists the distances otherwise', () {
      expect(
        say({...me, 4: 60}, {1: 80, 2: 70, 3: 75, 4: 65}, choice: marte),
        'You are ahead of Marte from 5m and 6m.',
      );
      expect(
        say(me, {1: 90, 2: 85, 3: 75}),
        'The league is ahead from 6m and 7m.',
      );
      expect(say(me, me), 'You are level with the league.');
    });

    test('says so when behind from most distances', () {
      expect(
        say(me, {1: 80, 2: 85, 3: 75}, choice: marte),
        'You are ahead from 5m. Marte is ahead from the other distances.',
      );
    });

    test('never says every distance about one', () {
      expect(say({3: 70}, {3: 60}), 'You are ahead of the league from 7m.');
    });

    test('practice points at the widest gap', () {
      expect(
        say(me, {1: 92, 2: 95, 3: 75}, choice: CompareChoice.practice),
        'The gap is biggest from 6m: 80% in the league, 95% in practice.',
      );
    });

    test('says nothing about a few putts', () {
      expect(say(me, {1: 5}, of: 9), isNull);
    });
  });
}
