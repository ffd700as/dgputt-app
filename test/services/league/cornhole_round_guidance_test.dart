import 'package:dgputt/models/cornhole_models.dart';
import 'package:dgputt/services/league/cornhole_round_guidance.dart';
import 'package:flutter_test/flutter_test.dart';

CornholeMatch _match(String a, String b, {required bool aWins}) =>
    CornholeMatch(
      id: '$a-$b',
      number: 1,
      player1: {'uid': a, 'displayName': a, 'winner': aWins},
      player2: {'uid': b, 'displayName': b, 'winner': !aWins},
      finished: true,
      started: true,
      startingMemberOffset: 0,
    );

void main() {
  test('Swiss round counts', () {
    expect(CornholeRoundGuidance.swissMin(10), 4);
    expect(CornholeRoundGuidance.swissRecommended(10), 5);
    expect(CornholeRoundGuidance.swissMax(10), 7);
    expect(CornholeRoundGuidance.roundRobinRounds(10), 9);
  });

  test('recommended never exceeds the maximum', () {
    for (int n = 2; n <= 64; n++) {
      expect(
        CornholeRoundGuidance.swissRecommended(n),
        lessThanOrEqualTo(CornholeRoundGuidance.swissMax(n)),
        reason: 'n=$n',
      );
    }
    expect(CornholeRoundGuidance.swissRecommended(2), 1);
  });

  test('records count byes as wins and sort best first', () {
    final records = cornholeRecords({
      0: [
        _match('a', 'b', aWins: true),
        CornholeMatch(
          id: 'bye',
          number: 2,
          player1: {'uid': 'c', 'displayName': 'c', 'winner': true},
          player2: {'uid': 'BYE', 'displayName': 'BYE', 'winner': false},
          finished: true,
          started: true,
          startingMemberOffset: 0,
        ),
      ],
      1: [_match('a', 'c', aWins: true)],
    }, 1);
    expect(records.map((r) => '${r.uid}${r.wins}-${r.losses}').toList(), [
      'a2-0',
      'c1-1',
      'b0-1',
    ]);
  });
}
