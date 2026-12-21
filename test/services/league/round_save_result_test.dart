import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/round.dart';
import 'package:dgputt/services/league/round_save_result.dart';
import 'package:flutter_test/flutter_test.dart';

LeaguePlayer _player(String uid, List<Round>? rounds) =>
    LeaguePlayer.fromJson(<String, dynamic>{'uid': uid, 'displayName': uid})
      ..rounds = rounds;

Round _round(List<int>? putts, {bool finished = false}) =>
    Round(puttsPerSequence: putts, finished: finished);

void main() {
  test('finds only open rounds without putts', () {
    final players = [
      _player('empty', [
        _round([0, 0]),
      ]),
      _player('no list', [_round(null)]),
      _player('started', [
        _round([3, 0]),
      ]),
      _player('saved', [
        _round([0, 0], finished: true),
      ]),
      _player('no round', []),
      _player('no rounds', null),
    ];
    expect(playersWithoutScores(players, 0).map((p) => p.uid), [
      'empty',
      'no list',
    ]);
  });

  test('looks at the asked round', () {
    final player = _player('a', [
      _round([3, 3]),
      _round([0, 0]),
    ]);
    expect(playersWithoutScores([player], 0), isEmpty);
    expect(playersWithoutScores([player], 1), [player]);
  });

  test('is complete only with nobody left out', () {
    expect(const RoundSaveResult().isComplete, true);
    expect(const RoundSaveResult(notSaved: ['a']).isComplete, false);
    expect(const RoundSaveResult(withoutScores: ['a']).isComplete, false);
  });

  test('a round is saved for a group only once everyone is saved', () {
    final saved = _player('saved', [
      _round([6], finished: true),
    ]);
    final open = _player('open', [
      _round([6]),
    ]);
    expect(areRoundsSaved([saved, saved], 0), isTrue);
    expect(areRoundsSaved([saved, open], 0), isFalse);
    expect(areRoundsSaved([saved], 1), isFalse);
    expect(areRoundsSaved([], 0), isFalse);
  });
}
