import 'package:dgputt/models/cornhole_models.dart';
import 'package:dgputt/services/league/cornhole_standings_service.dart';
import 'package:flutter_test/flutter_test.dart';

CornholeMatch match({
  required String p1,
  required String p2,
  List<int> p1Sequences = const <int>[2, 1, 2],
  List<int> p2Sequences = const <int>[1, 0, 1],
  int p1Score = 9,
  int p2Score = 4,
  bool finished = true,
  int number = 1,
  Map<String, dynamic>? ratingSummary,
  bool draw = false,
}) {
  return CornholeMatch(
    id: '$p1-$p2-$number',
    number: number,
    finished: finished,
    draw: draw,
    player1: <String, dynamic>{
      'uid': p1,
      'score': p1Score,
      'winner': p1Score > p2Score,
      'sequences': p1Sequences,
    },
    player2: <String, dynamic>{
      'uid': p2,
      'score': p2Score,
      'winner': p2Score > p1Score,
      'sequences': p2Sequences,
    },
    ratingSummary: ratingSummary,
  );
}

Map<String, dynamic> ratingSummary({
  required int p1Old,
  required int p1New,
  required int p2Old,
  required int p2New,
}) {
  return <String, dynamic>{
    'player1': <String, dynamic>{
      'old': p1Old,
      'new': p1New,
      'delta': p1New - p1Old,
    },
    'player2': <String, dynamic>{
      'old': p2Old,
      'new': p2New,
      'delta': p2New - p2Old,
    },
  };
}

/// A floating-teams match: the side uid is a pair id that lives for one round,
/// so what the standings can use is the member list the side carries.
CornholeMatch floatMatch({
  required String pairA,
  required String pairB,
  required Map<String, List<int>> sequences,
  int aScore = 11,
  int bScore = 7,
  int number = 1,
}) {
  Map<String, dynamic> side(String pairId, List<String> uids, int score) {
    return <String, dynamic>{
      'uid': pairId,
      'displayName': uids.join(' & '),
      'score': score,
      'winner': score == aScore ? aScore > bScore : bScore > aScore,
      'sequences': const <int>[],
      'members': <Map<String, dynamic>>[
        for (final String uid in uids)
          <String, dynamic>{
            'uid': uid,
            'displayName': uid,
            'sequences': sequences[uid] ?? const <int>[],
          },
      ],
    };
  }

  final List<String> aMembers = sequences.keys.take(2).toList();
  final List<String> bMembers = sequences.keys.skip(2).toList();

  return CornholeMatch(
    id: '$pairA-$pairB-$number',
    number: number,
    finished: true,
    player1: side(pairA, aMembers, aScore),
    player2: side(pairB, bMembers, bScore),
  );
}

void main() {
  group('what a cornhole event tallies', () {
    test('hits and putts come from the sets played, two putts a set', () {
      final CornholeStandings standings = CornholeStandingsService.build(
        entrantUids: const <String>['a', 'b'],
        matchesPerRound: <int, List<CornholeMatch>>{
          0: <CornholeMatch>[
            match(p1: 'a', p2: 'b', p1Sequences: const <int>[2, 1, 2]),
          ],
        },
      );

      expect(standings['a']!.hits, 5);
      expect(standings['a']!.attempts, 6);
      expect(standings['a']!.hitPct, closeTo(5 / 6, 0.0001));
      expect(standings['b']!.hits, 2);
      expect(standings['b']!.attempts, 6);
    });

    test('an unplayed entrant sorts below one who played, not above', () {
      final CornholeStandings standings = CornholeStandingsService.build(
        entrantUids: const <String>['a', 'b', 'c'],
        matchesPerRound: <int, List<CornholeMatch>>{
          0: <CornholeMatch>[match(p1: 'a', p2: 'b')],
        },
      );

      expect(standings['c']!.hitPct, -1);
      expect(standings.placeOf('c'), 3);
    });

    test('an unfinished match counts for nothing', () {
      final CornholeStandings standings = CornholeStandingsService.build(
        entrantUids: const <String>['a', 'b'],
        matchesPerRound: <int, List<CornholeMatch>>{
          0: <CornholeMatch>[match(p1: 'a', p2: 'b', finished: false)],
        },
      );

      expect(standings['a']!.roundsPlayed, 0);
      expect(standings['a']!.attempts, 0);
    });

    test('a bye is a win but throws no putts', () {
      final CornholeStandings standings = CornholeStandingsService.build(
        entrantUids: const <String>['a'],
        matchesPerRound: <int, List<CornholeMatch>>{
          0: <CornholeMatch>[
            match(
              p1: 'a',
              p2: 'BYE',
              p1Sequences: const <int>[],
              p2Sequences: const <int>[],
            ),
          ],
        },
      );

      expect(standings['a']!.wins, 1);
      expect(standings['a']!.roundsPlayed, 1);
      // A bye had no opponent, so it must not flatter the strength index.
      expect(standings['a']!.matchesPlayed, 0);
      expect(standings['a']!.attempts, 0);
    });
  });

  group('how a cornhole event ranks', () {
    test('wins lead, and hit share breaks a tie on wins', () {
      final CornholeStandings standings = CornholeStandingsService.build(
        entrantUids: const <String>['a', 'b', 'c', 'd'],
        matchesPerRound: <int, List<CornholeMatch>>{
          0: <CornholeMatch>[
            // a and c both win; a made more of its putts.
            match(
              p1: 'a',
              p2: 'b',
              number: 1,
              p1Sequences: const <int>[2, 2, 2],
              p2Sequences: const <int>[0, 0, 0],
            ),
            match(
              p1: 'c',
              p2: 'd',
              number: 2,
              p1Sequences: const <int>[1, 1, 1],
              p2Sequences: const <int>[0, 0, 0],
            ),
          ],
        },
      );

      expect(standings.ranked.map((s) => s.uid).toList(), <String>[
        'a',
        'c',
        'b',
        'd',
      ]);
      expect(standings.placeOf('a'), 1);
      expect(standings.placeOf('c'), 2);
    });

    test('places are strict, so two entrants never share one', () {
      final CornholeStandings standings = CornholeStandingsService.build(
        entrantUids: const <String>['a', 'b'],
        matchesPerRound: const <int, List<CornholeMatch>>{},
      );

      expect(standings.places.values.toList()..sort(), <int>[1, 2]);
    });
  });

  group('what the event did to a rating', () {
    test('the first rated match starts it and the last ends it', () {
      final CornholeStandings standings = CornholeStandingsService.build(
        entrantUids: const <String>['a', 'b'],
        matchesPerRound: <int, List<CornholeMatch>>{
          0: <CornholeMatch>[
            match(
              p1: 'a',
              p2: 'b',
              number: 1,
              ratingSummary: ratingSummary(
                p1Old: 1500,
                p1New: 1512,
                p2Old: 1500,
                p2New: 1488,
              ),
            ),
          ],
          1: <CornholeMatch>[
            match(
              p1: 'a',
              p2: 'b',
              number: 1,
              ratingSummary: ratingSummary(
                p1Old: 1512,
                p1New: 1520,
                p2Old: 1488,
                p2New: 1480,
              ),
            ),
          ],
        },
      );

      expect(standings['a']!.ratingOld, 1500);
      expect(standings['a']!.ratingNew, 1520);
      expect(standings['a']!.ratingDelta, 20);
      expect(standings['a']!.isRated, isTrue);

      expect(standings['b']!.ratingNew, 1480);
      expect(standings['b']!.ratingDelta, -20);
    });

    test('an unrated event leaves the rating unreported', () {
      final CornholeStandings standings = CornholeStandingsService.build(
        entrantUids: const <String>['a', 'b'],
        matchesPerRound: <int, List<CornholeMatch>>{
          0: <CornholeMatch>[match(p1: 'a', p2: 'b')],
        },
      );

      expect(standings['a']!.isRated, isFalse);
      expect(standings['a']!.ratingNew, isNull);
      expect(standings['a']!.ratingDelta, isNull);
    });
  });

  group('doubles', () {
    test('a member\'s match lands on their team', () {
      final CornholeStandings standings = CornholeStandingsService.build(
        entrantUids: const <String>['teamA', 'teamB'],
        isDoubles: true,
        memberToPair: const <String, String>{
          'a1': 'teamA',
          'a2': 'teamA',
          'b1': 'teamB',
          'b2': 'teamB',
        },
        matchesPerRound: <int, List<CornholeMatch>>{
          0: <CornholeMatch>[match(p1: 'a1', p2: 'b1')],
        },
      );

      expect(standings['teamA']!.wins, 1);
      expect(standings['teamA']!.hits, 5);
      expect(standings.placeOf('teamA'), 1);
    });
  });

  group('floating teams', () {
    test('both members take the team\'s win', () {
      final CornholeStandings standings = CornholeStandingsService.build(
        entrantUids: const <String>['a1', 'a2', 'b1', 'b2'],
        isDoubles: true,
        floatingTeams: true,
        matchesPerRound: <int, List<CornholeMatch>>{
          0: <CornholeMatch>[
            floatMatch(
              pairA: 'round0-a',
              pairB: 'round0-b',
              sequences: <String, List<int>>{
                'a1': <int>[2, 1],
                'a2': <int>[1, 1],
                'b1': <int>[1, 0],
                'b2': <int>[0, 1],
              },
            ),
          ],
        },
      );

      expect(standings['a1']!.wins, 1);
      expect(standings['a2']!.wins, 1);
      expect(standings['b1']!.wins, 0);
      expect(standings['b2']!.wins, 0);
      expect(standings['a1']!.scoreDiff, 4);
      expect(standings['b1']!.scoreDiff, -4);
    });

    test('hit rate is a player\'s own putts, not their partner\'s', () {
      final CornholeStandings standings = CornholeStandingsService.build(
        entrantUids: const <String>['a1', 'a2', 'b1', 'b2'],
        isDoubles: true,
        floatingTeams: true,
        matchesPerRound: <int, List<CornholeMatch>>{
          0: <CornholeMatch>[
            floatMatch(
              pairA: 'round0-a',
              pairB: 'round0-b',
              sequences: <String, List<int>>{
                'a1': <int>[2, 2],
                'a2': <int>[0, 0],
                'b1': <int>[1, 1],
                'b2': <int>[1, 1],
              },
            ),
          ],
        },
      );

      expect(standings['a1']!.hits, 4);
      expect(standings['a1']!.attempts, 4);
      expect(standings['a1']!.hitPct, 1.0);
      expect(standings['a2']!.hits, 0);
      expect(standings['a2']!.attempts, 4);
      expect(standings['a2']!.hitPct, 0.0);
    });

    test('points follow a player across the teams they were part of', () {
      final CornholeStandings standings = CornholeStandingsService.build(
        entrantUids: const <String>['a1', 'a2', 'b1', 'b2'],
        isDoubles: true,
        floatingTeams: true,
        matchesPerRound: <int, List<CornholeMatch>>{
          0: <CornholeMatch>[
            floatMatch(
              pairA: 'r0-a',
              pairB: 'r0-b',
              sequences: <String, List<int>>{
                'a1': <int>[2],
                'a2': <int>[1],
                'b1': <int>[1],
                'b2': <int>[1],
              },
            ),
          ],
          // Round two redraws the teams: a1 partners b1 this time.
          1: <CornholeMatch>[
            floatMatch(
              pairA: 'r1-a',
              pairB: 'r1-b',
              number: 2,
              sequences: <String, List<int>>{
                'a1': <int>[2],
                'b1': <int>[2],
                'a2': <int>[0],
                'b2': <int>[0],
              },
            ),
          ],
        },
      );

      // a1 won on both teams; a2 won once and lost once.
      expect(standings['a1']!.wins, 2);
      expect(standings['b1']!.wins, 1);
      expect(standings['a2']!.wins, 1);
      expect(standings['b2']!.wins, 0);
      expect(standings.placeOf('a1'), 1);
    });

    test('a lone entrant is scored like any other side', () {
      final CornholeMatch soloMatch = CornholeMatch(
        id: 'solo',
        number: 1,
        finished: true,
        player1: <String, dynamic>{
          'uid': 'r0-solo',
          'score': 11,
          'winner': true,
          'members': <Map<String, dynamic>>[
            <String, dynamic>{
              'uid': 'a1',
              'sequences': <int>[2, 2],
            },
          ],
        },
        player2: <String, dynamic>{
          'uid': 'r0-pair',
          'score': 5,
          'winner': false,
          'members': <Map<String, dynamic>>[
            <String, dynamic>{
              'uid': 'b1',
              'sequences': <int>[1],
            },
            <String, dynamic>{
              'uid': 'b2',
              'sequences': <int>[0],
            },
          ],
        },
      );

      final CornholeStandings standings = CornholeStandingsService.build(
        entrantUids: const <String>['a1', 'b1', 'b2'],
        isDoubles: true,
        floatingTeams: true,
        matchesPerRound: <int, List<CornholeMatch>>{
          0: <CornholeMatch>[soloMatch],
        },
      );

      expect(standings['a1']!.wins, 1);
      expect(standings['a1']!.hits, 4);
      expect(standings['b1']!.wins, 0);
      expect(standings['b2']!.roundsPlayed, 1);
    });
  });

  group('draws', () {
    test('a draw gives both sides 1 point and a win gives 2', () {
      final CornholeStandings standings = CornholeStandingsService.build(
        entrantUids: <String>['a', 'b', 'c'],
        matchesPerRound: <int, List<CornholeMatch>>{
          0: <CornholeMatch>[
            match(p1: 'a', p2: 'b', p1Score: 11, p2Score: 11, draw: true),
          ],
          1: <CornholeMatch>[match(p1: 'c', p2: 'a', p1Score: 11, p2Score: 7)],
        },
      );

      expect(standings['a']!.draws, 1);
      expect(standings['a']!.wins, 0);
      expect(standings['a']!.points, 1);
      expect(standings['b']!.points, 1);
      expect(standings['c']!.points, 2);
      expect(standings.ranked.first.uid, 'c');
    });

    test('two draws are worth one win and one loss', () {
      final CornholeStandings standings = CornholeStandingsService.build(
        entrantUids: <String>['drawer', 'winner', 'x', 'y'],
        matchesPerRound: <int, List<CornholeMatch>>{
          0: <CornholeMatch>[
            match(p1: 'drawer', p2: 'x', p1Score: 11, p2Score: 11, draw: true),
            match(p1: 'winner', p2: 'y', p1Score: 11, p2Score: 3, number: 2),
          ],
          1: <CornholeMatch>[
            match(p1: 'drawer', p2: 'y', p1Score: 12, p2Score: 12, draw: true),
            match(p1: 'x', p2: 'winner', p1Score: 11, p2Score: 3, number: 2),
          ],
        },
      );

      expect(standings['drawer']!.points, 2);
      expect(standings['winner']!.points, 2);
      expect(standings['x']!.points, 3);
      expect(standings.placeOf('x'), 1);
      expect(standings.placeOf('y'), 4);
    });

    test('a level cancelled match that is not a draw counts for no one', () {
      final CornholeStandings standings = CornholeStandingsService.build(
        entrantUids: <String>['a', 'b'],
        matchesPerRound: <int, List<CornholeMatch>>{
          0: <CornholeMatch>[
            match(
              p1: 'a',
              p2: 'b',
              p1Score: 0,
              p2Score: 0,
              p1Sequences: const <int>[],
              p2Sequences: const <int>[],
            ),
          ],
        },
      );

      expect(standings['a']!.points, 0);
      expect(standings['a']!.draws, 0);
      expect(standings['b']!.points, 0);
    });

    test('a draw counts as half a win for strength of schedule', () {
      final CornholeStandings standings = CornholeStandingsService.build(
        entrantUids: <String>['a', 'b'],
        matchesPerRound: <int, List<CornholeMatch>>{
          0: <CornholeMatch>[
            match(p1: 'a', p2: 'b', p1Score: 11, p2Score: 11, draw: true),
          ],
        },
      );

      expect(standings['a']!.winPct, 0.5);
      expect(standings['a']!.sos, 0.5);
    });
  });
}
