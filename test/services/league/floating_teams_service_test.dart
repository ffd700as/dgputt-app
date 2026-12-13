import 'dart:math';

import 'package:dgputt/models/cornhole_models.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/services/league/floating_teams_service.dart';
import 'package:flutter_test/flutter_test.dart';

List<LeaguePlayer> roster(int count) {
  const List<String> names = <String>[
    'Erlend',
    'Jonathan',
    'Atle',
    'Mia',
    'Sander',
    'Tuva',
    'Kasper',
    'Nora',
    'Vetle',
    'Ida',
  ];
  return <LeaguePlayer>[
    for (int i = 0; i < count; i++)
      LeaguePlayer(uid: 'p$i', displayName: names[i % names.length]),
  ];
}

/// One finished match between two floating teams, written the way the service
/// writes them: the side carries its members, the side uid is the pair id.
CornholeMatch teamMatch({
  required List<String> side1,
  required List<String> side2,
  int number = 1,
  Map<String, List<int>> sequences = const <String, List<int>>{},
}) {
  Map<String, dynamic> side(List<String> uids, String pairId) {
    return <String, dynamic>{
      'uid': uids.isEmpty ? 'BYE' : pairId,
      'displayName': uids.isEmpty ? 'BYE' : uids.join(' & '),
      'score': 0,
      'winner': false,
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

  return CornholeMatch(
    id: 'm$number-${side1.join()}-${side2.join()}',
    number: number,
    finished: true,
    player1: side(side1, 'pair-a$number'),
    player2: side(side2, 'pair-b$number'),
  );
}

Set<String> partnerKeysOf(FloatingTeamsDraw draw) {
  return <String>{
    for (final FloatingTeam team in draw.teams)
      if (team.members.length == 2)
        FloatingTeamsService.pairKey(
          team.memberUids.first,
          team.memberUids.last,
        ),
  };
}

void main() {
  // A fixed seed keeps a draw reproducible; the properties asserted below hold
  // for any seed, so this only stops a rare shuffle from flaking the suite.
  FloatingTeamsService service({int seed = 7}) =>
      FloatingTeamsService(rng: Random(seed));

  group('how a round is drawn', () {
    test('an even field is all pairs', () {
      final FloatingTeamsDraw draw = service().drawTeams(
        available: roster(8),
        partnerCounts: const <String, int>{},
        soloCounts: const <String, int>{},
      );

      expect(draw.teams.length, 4);
      expect(draw.teams.every((t) => t.members.length == 2), isTrue);
      expect(
        draw.teams.expand((t) => t.memberUids).toSet().length,
        8,
        reason: 'every player is drawn exactly once',
      );
    });

    test('an odd field leaves exactly one player alone', () {
      final FloatingTeamsDraw draw = service().drawTeams(
        available: roster(7),
        partnerCounts: const <String, int>{},
        soloCounts: const <String, int>{},
      );

      expect(draw.teams.where((t) => t.isSolo).length, 1);
      expect(draw.teams.length, 4);
      expect(draw.teams.expand((t) => t.memberUids).toSet().length, 7);
    });

    test('the lone slot goes to whoever has had it least', () {
      final FloatingTeamsDraw draw = service().drawTeams(
        available: roster(5),
        partnerCounts: const <String, int>{},
        soloCounts: const <String, int>{
          'p0': 1,
          'p1': 1,
          'p2': 1,
          'p3': 1,
          'p4': 0,
        },
      );

      expect(
        draw.teams.where((t) => t.isSolo).expand((t) => t.memberUids),
        contains('p4'),
        reason: 'the player who has been alone least is still alone',
      );
    });

    test('an even number of players left over play each other, not a bye', () {
      // Six players are three pairs, which would leave one pair without an
      // opponent. They are split into two lone players who meet instead.
      final FloatingTeamsDraw draw = service().drawTeams(
        available: roster(6),
        partnerCounts: const <String, int>{},
        soloCounts: const <String, int>{},
      );

      expect(draw.teams.length, 4);
      expect(draw.teams.where((t) => t.isSolo).length, 2);
      expect(draw.fixedMatchups.length, 1);
      final List<int> fixed = draw.fixedMatchups.single;
      expect(draw.teams[fixed[0]].isSolo, isTrue);
      expect(draw.teams[fixed[1]].isSolo, isTrue);

      final List<List<int>> matchups = service().pairTeamsIntoMatches(
        teams: draw.teams,
        opponentCounts: const <String, int>{},
        byeCounts: const <String, int>{},
        fixed: draw.fixedMatchups,
      );
      expect(matchups.length, 2);
      expect(matchups.any((m) => m.contains(-1)), isFalse);
      expect(
        matchups.any((m) => m.contains(fixed[0]) && m.contains(fixed[1])),
        isTrue,
      );
    });

    test('five players leave nobody on a walkover', () {
      final FloatingTeamsDraw draw = service().drawTeams(
        available: roster(5),
        partnerCounts: const <String, int>{},
        soloCounts: const <String, int>{},
      );
      final List<List<int>> matchups = service().pairTeamsIntoMatches(
        teams: draw.teams,
        opponentCounts: const <String, int>{},
        byeCounts: const <String, int>{},
        fixed: draw.fixedMatchups,
      );

      expect(draw.teams.expand((t) => t.memberUids).toSet().length, 5);
      expect(matchups.length, 2);
      expect(matchups.any((m) => m.contains(-1)), isFalse);
    });

    test('the pair split off is the one that has been alone least', () {
      final FloatingTeamsDraw draw = service().drawTeams(
        available: roster(6),
        // Only p0p1, p2p3 and p4p5 are unused, so those are the pairs drawn.
        partnerCounts: <String, int>{
          for (int i = 0; i < 6; i++)
            for (int j = i + 1; j < 6; j++)
              if (!(i.isEven && j == i + 1))
                FloatingTeamsService.pairKey('p$i', 'p$j'): 1,
        },
        soloCounts: const <String, int>{
          'p0': 3,
          'p1': 3,
          'p2': 3,
          'p3': 3,
          'p4': 0,
          'p5': 0,
        },
      );

      final Set<String> solos = draw.teams
          .where((t) => t.isSolo)
          .expand((t) => t.memberUids)
          .toSet();
      expect(solos, <String>{'p4', 'p5'});
    });

    test('a team is named by its players, never by a team name', () {
      final FloatingTeamsDraw draw = service().drawTeams(
        available: <LeaguePlayer>[
          LeaguePlayer(uid: 'p0', displayName: 'Erlend'),
          LeaguePlayer(uid: 'p1', displayName: 'Jonathan'),
        ],
        partnerCounts: const <String, int>{},
        soloCounts: const <String, int>{},
      );

      expect(
        draw.teams.single.label,
        anyOf('Erlend & Jonathan', 'Jonathan & Erlend'),
      );
    });
  });

  group('how partnerships rotate', () {
    test(
      'a partnership already drawn is not drawn again while any is left',
      () {
        final List<LeaguePlayer> field = roster(4);
        final Map<String, int> used = <String, int>{
          FloatingTeamsService.pairKey('p0', 'p1'): 1,
          FloatingTeamsService.pairKey('p2', 'p3'): 1,
        };

        final FloatingTeamsDraw draw = service().drawTeams(
          available: field,
          partnerCounts: used,
          soloCounts: const <String, int>{},
        );

        expect(partnerKeysOf(draw).intersection(used.keys.toSet()), isEmpty);
        expect(draw.cycleReset, isFalse);
      },
    );

    test(
      'a four-player field gets through all three pairings, then resets',
      () {
        final List<LeaguePlayer> field = roster(4);
        final Map<String, int> used = <String, int>{};
        final Set<String> seen = <String>{};

        for (int round = 0; round < 3; round++) {
          final FloatingTeamsDraw draw = service(seed: round).drawTeams(
            available: field,
            partnerCounts: used,
            soloCounts: const <String, int>{},
          );
          expect(
            draw.cycleReset,
            isFalse,
            reason: 'round ${round + 1} still had an unused pairing',
          );
          for (final String key in partnerKeysOf(draw)) {
            expect(seen.add(key), isTrue, reason: '$key was drawn twice');
            used[key] = (used[key] ?? 0) + 1;
          }
        }

        // Six players' worth of combinations across three rounds: every pair of
        // the four has now partnered exactly once.
        expect(seen.length, 6);

        final FloatingTeamsDraw fourth = service().drawTeams(
          available: field,
          partnerCounts: used,
          soloCounts: const <String, int>{},
        );
        expect(fourth.cycleReset, isTrue);
        expect(fourth.teams.length, 2);
      },
    );

    test('a player who joins late has no history to avoid', () {
      final List<LeaguePlayer> field = roster(4);
      final Map<String, int> used = <String, int>{
        for (int i = 0; i < 3; i++)
          for (int j = i + 1; j < 3; j++)
            FloatingTeamsService.pairKey('p$i', 'p$j'): 1,
      };

      final FloatingTeamsDraw draw = service().drawTeams(
        available: field,
        partnerCounts: used,
        soloCounts: const <String, int>{},
      );

      // p3 is new, so a pairing involving them is the only unused option left.
      expect(partnerKeysOf(draw).any((k) => k.contains('p3')), isTrue);
      expect(draw.cycleReset, isFalse);
    });
  });

  group('how teams are matched up', () {
    List<FloatingTeam> teamsOf(List<List<String>> groups) {
      return <FloatingTeam>[
        for (final List<String> g in groups)
          FloatingTeam(<LeaguePlayer>[
            for (final String uid in g)
              LeaguePlayer(uid: uid, displayName: uid),
          ]),
      ];
    }

    test('opponents who have already met are avoided', () {
      final List<FloatingTeam> teams = teamsOf(<List<String>>[
        <String>['p0', 'p1'],
        <String>['p2', 'p3'],
        <String>['p4', 'p5'],
        <String>['p6', 'p7'],
      ]);

      final List<List<int>> matchups = service().pairTeamsIntoMatches(
        teams: teams,
        opponentCounts: <String, int>{
          FloatingTeamsService.pairKey('p0', 'p2'): 1,
          FloatingTeamsService.pairKey('p1', 'p3'): 1,
          FloatingTeamsService.pairKey('p4', 'p6'): 1,
          FloatingTeamsService.pairKey('p5', 'p7'): 1,
        },
        byeCounts: const <String, int>{},
      );

      expect(matchups.length, 2);
      final Set<String> pairedTeams = <String>{
        for (final List<int> m in matchups) '${m[0]}v${m[1]}',
      };
      // 0v1 and 2v3 are the repeats, so the draw must cross them instead.
      expect(pairedTeams.contains('0v1'), isFalse);
      expect(pairedTeams.contains('2v3'), isFalse);
    });

    test('an odd number of teams gives the bye to the least rested', () {
      final List<FloatingTeam> teams = teamsOf(<List<String>>[
        <String>['p0', 'p1'],
        <String>['p2', 'p3'],
        <String>['p4', 'p5'],
      ]);

      final List<List<int>> matchups = service().pairTeamsIntoMatches(
        teams: teams,
        opponentCounts: const <String, int>{},
        byeCounts: const <String, int>{'p0': 1, 'p1': 1, 'p2': 1, 'p3': 1},
      );

      final List<int> bye = matchups.firstWhere((m) => m.contains(-1));
      final int resting = bye.firstWhere((i) => i >= 0);
      expect(teams[resting].memberUids, <String>['p4', 'p5']);
    });

    test('fewer than two teams is no match at all', () {
      expect(
        service().pairTeamsIntoMatches(
          teams: teamsOf(<List<String>>[
            <String>['p0', 'p1'],
          ]),
          opponentCounts: const <String, int>{},
          byeCounts: const <String, int>{},
        ),
        isEmpty,
      );
    });
  });

  group('what the history is read from', () {
    test('partners and opponents come off the matches already played', () {
      final Map<int, List<CornholeMatch>> played = <int, List<CornholeMatch>>{
        0: <CornholeMatch>[
          teamMatch(side1: <String>['p0', 'p1'], side2: <String>['p2', 'p3']),
        ],
      };

      expect(FloatingTeamsService.partnerHistory(played), <String, int>{
        FloatingTeamsService.pairKey('p0', 'p1'): 1,
        FloatingTeamsService.pairKey('p2', 'p3'): 1,
      });
      expect(
        FloatingTeamsService.opponentHistory(
          played,
        )[FloatingTeamsService.pairKey('p0', 'p3')],
        1,
      );
    });

    test('a redrawn round is left out, releasing its partnerships', () {
      final Map<int, List<CornholeMatch>> played = <int, List<CornholeMatch>>{
        0: <CornholeMatch>[
          teamMatch(side1: <String>['p0', 'p1'], side2: <String>['p2', 'p3']),
        ],
        1: <CornholeMatch>[
          teamMatch(side1: <String>['p0', 'p2'], side2: <String>['p1', 'p3']),
        ],
      };

      final Map<String, int> withoutRoundOne =
          FloatingTeamsService.partnerHistory(played, excludeRound: 1);

      expect(
        withoutRoundOne.containsKey(FloatingTeamsService.pairKey('p0', 'p2')),
        isFalse,
      );
      expect(withoutRoundOne[FloatingTeamsService.pairKey('p0', 'p1')], 1);
    });

    test('a lone entrant and a bye are both counted', () {
      final Map<int, List<CornholeMatch>> played = <int, List<CornholeMatch>>{
        0: <CornholeMatch>[
          teamMatch(side1: <String>['p4'], side2: <String>['p0', 'p1']),
          teamMatch(
            side1: <String>['p2', 'p3'],
            side2: const <String>[],
            number: 2,
          ),
        ],
      };

      expect(FloatingTeamsService.soloHistory(played), <String, int>{'p4': 1});
      expect(FloatingTeamsService.byeHistory(played), <String, int>{
        'p2': 1,
        'p3': 1,
      });
    });

    test('a lone player who drew the bye rested, and did not solo', () {
      // An odd roster where the solo entrant is the one who sits out. The
      // side facing BYE is a side of one, which used to read as having played
      // 1-v-2 and passed them over for the next real solo slot.
      final Map<int, List<CornholeMatch>> played = <int, List<CornholeMatch>>{
        0: <CornholeMatch>[
          teamMatch(side1: <String>['p0', 'p1'], side2: <String>['p2', 'p3']),
          teamMatch(side1: <String>['p4'], side2: const <String>[], number: 2),
        ],
      };

      expect(FloatingTeamsService.soloHistory(played), isEmpty);
      expect(FloatingTeamsService.byeHistory(played), <String, int>{'p4': 1});
    });
  });
}
