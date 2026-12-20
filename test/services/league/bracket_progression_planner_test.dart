import 'package:dgputt/services/league/bracket_progression_planner.dart';
import 'package:dgputt/services/league/bracket_sync_service.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _side(
  String uid, {
  int score = 0,
  bool winner = false,
  List<String>? members,
}) => <String, dynamic>{
  'uid': uid,
  'displayName': uid,
  'score': score,
  'winner': winner,
  'members': <Map<String, dynamic>>[
    for (final String m in members ?? <String>[uid])
      <String, dynamic>{'uid': m, 'displayName': m},
  ],
};

List<BracketSlotChange> _plan(
  Map<String, dynamic> first,
  Map<String, dynamic> next,
) => const BracketProgressionPlanner().plan(
  BracketProgressionPlanner.parse(<Object?>[
    <String, dynamic>{
      'a': <String, dynamic>{'nextMatchId': 'b', 'nextSlot': 'A', ...first},
    },
    <String, dynamic>{
      'b': <String, dynamic>{'sourceA': 'A1', ...next},
    },
  ]),
  displayNameForUid: (String uid) => uid,
);

void main() {
  test('a bye goes straight through', () {
    final List<BracketSlotChange> changes = _plan(<String, dynamic>{
      'player1': _side('Ada'),
      'player2': _side('BYE'),
    }, <String, dynamic>{});
    expect(changes.single.uid, 'Ada');
    expect(changes.single.sideKey, 'player1');
  });

  test('a doubles winner brings the partner', () {
    final List<BracketSlotChange> changes = _plan(<String, dynamic>{
      'finished': true,
      'player1': _side('p1', winner: true, members: <String>['Ada', 'Bo']),
      'player2': _side('p2', members: <String>['Cy', 'Di']),
    }, <String, dynamic>{});
    expect(
      (changes.single.side['members'] as List).map((m) => (m as Map)['uid']),
      <String>['Ada', 'Bo'],
    );
  });

  test('a reopened match takes its winner back out', () {
    final List<BracketSlotChange> changes = _plan(
      <String, dynamic>{
        'finished': false,
        'player1': _side('Ada', score: 20),
        'player2': _side('Bo', score: 20),
      },
      <String, dynamic>{'player1': _side('Ada')},
    );
    expect(changes.single.uid, '');
    expect(changes.single.side['displayName'], 'Winner A1');
  });

  test('a match under way is left alone', () {
    expect(
      _plan(
        <String, dynamic>{
          'finished': true,
          'player1': _side('Ada', winner: true),
          'player2': _side('Bo'),
        },
        <String, dynamic>{'player1': _side('Bo', score: 6)},
      ),
      isEmpty,
    );
  });

  test('groups follow the match order and only list what differs', () {
    final Map<String, Object?> updates = BracketSyncService.groupUpdates(
      BracketProgressionPlanner.parse(<Object?>[
        <String, dynamic>{
          'a': <String, dynamic>{
            'player1': _side('p1', members: <String>['Ada']),
            'player2': _side('BYE'),
          },
          'b': <String, dynamic>{'player1': _side('Bo')},
        },
      ]),
      <String, dynamic>{
        'Ada': <String, dynamic>{
          'rounds': <Object?>[
            <String, dynamic>{'group': 1},
          ],
        },
        'Bo': <String, dynamic>{},
        'Cy': <String, dynamic>{
          'rounds': <Object?>[
            <String, dynamic>{'group': 4},
          ],
        },
      },
    );
    expect(updates, <String, Object?>{
      '_players/Bo/rounds/0/group': 2,
      '_players/Cy/rounds/0/group': 0,
    });
  });
}
