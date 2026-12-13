import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/services/league/bracket_match_rule_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// HORSE with PIG (3 lives) on 2 stations of 2 putts.
const _horse = FormatConfig(
  id: 'custom',
  name: 'T',
  version: 1,
  stations: [
    StationDef(key: 'S1', putts: 2),
    StationDef(key: 'S2', putts: 2),
  ],
  roundEnd: RoundEnd.survival,
  survivalLivesStyle: SurvivalLivesStyle.word,
  survivalPutting: SurvivalPutting.fixedPutts,
  horseWord: 'PIG',
  maxLaps: 3,
);

Map<String, dynamic> _side(
  String uid,
  List<int> hits, {
  List<int>? putts,
  List<int> tbHits = const [],
  List<int> tbPutts = const [],
}) => {
  'uid': uid,
  'sequences': hits,
  'puttsPerSequence': putts ?? List<int>.filled(hits.length, 2),
  'tieBreakSequences': tbHits,
  'tieBreakPuttsPerSequence': tbPutts,
};

void main() {
  final service = BracketMatchRuleService();

  BracketMatchRuleResult result(
    FormatConfig cfg,
    Map<String, dynamic> a,
    Map<String, dynamic> b, {
    bool doubles = false,
    MatchTime Function(String uid, int misses)? timeFor,
  }) => service.resultOf(
    cfg: cfg,
    side1: a,
    side2: b,
    doubles: doubles,
    tieBreakPutts: 2,
    tieBreakScore: (hits) => hits.fold<int>(0, (s, h) => s + h),
    timeFor: timeFor,
  );

  test('regulation winner scores 1, the loser 0; finished', () {
    final r = result(_horse, _side('a', [0, 1]), _side('b', [2, 1]));
    expect(r.winner, 1);
    expect(r.finished, isTrue);
    expect([r.scoreA, r.scoreB], [0, 1]);
    expect(r.pages, 2);
  });

  test('a tie goes to tie-break stations after the last regulation one', () {
    final tied = result(_horse, _side('a', [0, 1]), _side('b', [1, 0]));
    expect(tied.regulation.tied, isTrue);
    expect(tied.finished, isFalse);
    expect(tied.pages, 3); // regulation 2, then tie-break 1
    final settled = result(
      _horse,
      _side('a', [0, 1], tbHits: [2], tbPutts: [2]),
      _side('b', [1, 0], tbHits: [1], tbPutts: [2]),
    );
    expect(settled.winner, 0);
    expect([settled.scoreA, settled.scoreB], [2, 1]);
  });

  test('doubles reads each member; partners share the letters', () {
    final a = {
      'uid': 'team-a',
      'members': [
        _side('a1', [1, 1]),
        _side('a2', [1, 1]),
      ],
    };
    final b = {
      'uid': 'team-b',
      'members': [
        _side('b1', [2, 2]),
        _side('b2', [2, 2]),
      ],
    };
    // Team A misses 2 per station: out on S2 (4 >= 3).
    final r = result(_horse, a, b, doubles: true);
    expect(r.winner, 1);
  });

  test('Time asks each member for their time with penalties', () {
    final cfg = _horse.copyWith(roundEnd: RoundEnd.time);
    final r = result(
      cfg,
      _side('a', [2, 1]),
      _side('b', [2, 2]),
      timeFor: (uid, misses) => (
        ms: (uid == 'a' ? 30000 : 34000) + misses * 5000,
        isFinal: true,
        endAt: null,
      ),
    );
    // A: 30 s + 1 miss (35 s), B: 34 s.
    expect(r.winner, 1);
  });

  test('a singles side reads itself, not a placeholder member', () {
    final a = {
      ..._side('a', [2, 2]),
      'members': [
        {'uid': 'a', 'sequences': <int>[]},
      ],
    };
    final members = service.membersOf(a, doubles: false);
    expect(members.single['sequences'], [2, 2]);
  });
}
