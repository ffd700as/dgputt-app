import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/match_rules.dart';
import 'package:dgputt/services/league/bracket_score_service.dart';

/// A side's time for the Time win condition: [ms] with penalties, and
/// whether it can still change.
/// A member's time in a timed round, whether it's final, and with a time
/// limit the station sequences that count once it ran out (else null).
typedef MatchTime = ({int ms, bool isFinal, int? endAt});

/// Result of a bracket match under a match rule (see [MatchRules]).
class BracketMatchRuleResult {
  const BracketMatchRuleResult({
    required this.regulation,
    required this.tieBreak,
    required this.scoreA,
    required this.scoreB,
  });

  final MatchRegulation regulation;

  /// Null unless regulation ended level.
  final MatchTieBreak? tieBreak;

  /// Side scores the bracket compares: 1 for winning regulation, plus
  /// tie-break points. Higher wins, as for Score.
  final int scoreA;
  final int scoreB;

  /// 0 for side A, 1 for side B, null while open.
  int? get winner => regulation.winner ?? tieBreak?.winner;

  bool get finished => winner != null;

  /// Station pages to show: regulation, then the tie-break stations.
  int get pages => regulation.stations + (tieBreak?.stations ?? 0);
}

/// Decides bracket matches whose win condition isn't Score, from the match
/// sides as stored (`sequences`, `puttsPerSequence`, tie-break lists, and
/// `members` for doubles). Pure logic: no Firebase, no UI.
class BracketMatchRuleService {
  BracketMatchRuleService([BracketScoreService? scores])
    : _scores = scores ?? BracketScoreService();

  final BracketScoreService _scores;

  /// The members of [side]: each doubles member, or the side itself.
  List<Map<String, dynamic>> membersOf(
    Map<String, dynamic> side, {
    required bool doubles,
  }) {
    final List<Map<String, dynamic>> members =
        ((side['members'] as List?) ?? const <dynamic>[])
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .where((m) {
              final String uid = m['uid']?.toString() ?? '';
              return uid.isNotEmpty && uid != 'BYE';
            })
            .toList();
    return doubles && members.isNotEmpty ? members : [side];
  }

  /// [side] as a [MatchSide]. [timeFor] gives a member's time in a Time
  /// round, by uid and their misses.
  MatchSide sideOf(
    Map<String, dynamic> side, {
    required bool doubles,
    MatchTime Function(String uid, int misses)? timeFor,
  }) {
    return MatchSide(
      doubles: doubles,
      members: [
        for (final Map<String, dynamic> m in membersOf(side, doubles: doubles))
          _member(m, timeFor),
      ],
    );
  }

  MatchMember _member(
    Map<String, dynamic> m,
    MatchTime Function(String uid, int misses)? timeFor,
  ) {
    final List<int> hits = _scores.parseIntList(m['sequences']);
    final List<int> putts = _scores.parseIntList(m['puttsPerSequence']);
    final List<int> masks = _scores.parseIntList(m['madePerSequence']);
    int misses = 0;
    for (int i = 0; i < putts.length; i++) {
      final int miss = putts[i] - (i < hits.length ? hits[i] : 0);
      if (miss > 0) misses += miss;
    }
    final MatchTime? time = timeFor?.call(m['uid']?.toString() ?? '', misses);
    return (
      hits: hits,
      putts: putts,
      masks: masks.isEmpty ? null : masks,
      timeMs: time?.ms ?? 0,
      timeFinal: time?.isFinal ?? false,
      timeUpEnd: time?.endAt,
    );
  }

  /// The match result between [side1] and [side2] under [cfg]'s win
  /// condition. Tie-break stations have [tieBreakPutts] putts each and
  /// score [tieBreakScore] points.
  BracketMatchRuleResult resultOf({
    required FormatConfig cfg,
    required Map<String, dynamic> side1,
    required Map<String, dynamic> side2,
    required bool doubles,
    required int tieBreakPutts,
    required int Function(List<int> hits) tieBreakScore,
    MatchTime Function(String uid, int misses)? timeFor,
  }) {
    final MatchRegulation reg = cfg.matchRegulation(
      sideOf(side1, doubles: doubles, timeFor: timeFor),
      sideOf(side2, doubles: doubles, timeFor: timeFor),
    );
    final List<int> tbHitsA = _scores.parseIntList(side1['tieBreakSequences']);
    final List<int> tbHitsB = _scores.parseIntList(side2['tieBreakSequences']);
    final MatchTieBreak? tb = reg.tied
        ? MatchRules.tieBreak(
            hitsA: tbHitsA,
            puttsA: _scores.parseIntList(side1['tieBreakPuttsPerSequence']),
            hitsB: tbHitsB,
            puttsB: _scores.parseIntList(side2['tieBreakPuttsPerSequence']),
            putts: tieBreakPutts,
          )
        : null;
    return BracketMatchRuleResult(
      regulation: reg,
      tieBreak: tb,
      scoreA:
          (reg.winner == 0 ? 1 : 0) + (tb != null ? tieBreakScore(tbHitsA) : 0),
      scoreB:
          (reg.winner == 1 ? 1 : 0) + (tb != null ? tieBreakScore(tbHitsB) : 0),
    );
  }
}
