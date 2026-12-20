import 'dart:math';

import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/match_rules.dart';
import 'package:dgputt/models/round.dart';
import 'package:dgputt/services/league/bracket_match_rule_service.dart';
import 'package:dgputt/services/league/stations/stations_stats_round.dart';

/// Field on an event that marks which bracket rounds are in the players'
/// statistics: `{round}/{matchId}/{uid}`. Kept outside `matches`, which
/// other phones write back whole.
const String bracketStatsSavedField = 'statsSaved';

/// One player's round in a bracket match, for their personal statistics.
typedef BracketStatsRound = ({String uid, StationsStatsRound stats});

/// Turns a decided Stations bracket match into a statistics round for each
/// player, from the match sides as stored.
///
/// Tie-break stations aren't part of the format, so they never count. A
/// player whose match ended before their own round did gets an incomplete
/// round: the putts count, the result doesn't.
class BracketStatsRounds {
  BracketStatsRounds([BracketMatchRuleService? rules])
    : _rules = rules ?? BracketMatchRuleService();

  final BracketMatchRuleService _rules;

  /// [timeFor] is as in [BracketMatchRuleService.sideOf]; [clockMsFor] is a
  /// player's time without penalties. Both are only used in timed rounds.
  List<BracketStatsRound> forMatch({
    required FormatConfig cfg,
    required Map<String, dynamic> side1,
    required Map<String, dynamic> side2,
    required bool doubles,
    required int roundIndex,
    MatchTime Function(String uid, int misses)? timeFor,
    int Function(String uid)? clockMsFor,
  }) {
    if (!cfg.savesToStats) return const <BracketStatsRound>[];

    final List<Map<String, dynamic>> sides = [side1, side2];
    // Nobody to play against: no match, so no round.
    if (sides.any((s) => s['uid']?.toString() == 'BYE')) {
      return const <BracketStatsRound>[];
    }
    final List<MatchSide> matchSides = [
      for (final Map<String, dynamic> s in sides)
        _rules.sideOf(s, doubles: doubles, timeFor: timeFor),
    ];
    final int stations = cfg.usesMatchRule
        ? cfg.matchRegulation(matchSides[0], matchSides[1]).stations
        : cfg.stations.length;

    final List<BracketStatsRound> out = <BracketStatsRound>[];
    for (int i = 0; i < sides.length; i++) {
      final List<Map<String, dynamic>> members = _rules.membersOf(
        sides[i],
        doubles: doubles,
      );
      for (int j = 0; j < members.length; j++) {
        final String uid = members[j]['uid']?.toString() ?? '';
        if (uid.isEmpty) continue;
        final MatchMember m = matchSides[i].members[j];
        // Doubles share the lives and the target.
        final bool teamResult = doubles && (cfg.isHorse || cfg.isTargetRound);
        final TargetProgress? progress = teamResult
            ? _teamProgress(cfg, matchSides[i], j, stations)
            : _ownProgress(cfg, m, stations);
        final StationsStatsRound? stats = StationsStatsRound.from(
          cfg: cfg,
          round: Round(
            hitsPerSequence: m.hits,
            puttsPerSequence: m.putts,
            madePerSequence: m.masks,
          ),
          roundIndex: roundIndex,
          progress: progress,
          timeMs: cfg.isTimed ? clockMsFor?.call(uid) : null,
          teamResult: teamResult,
          cutShort: !_playedOut(cfg, m, progress),
        );
        if (stats != null) out.add((uid: uid, stats: stats));
      }
    }
    return out;
  }

  /// Where [m]'s own round ended, or null when every station is played once.
  TargetProgress? _ownProgress(FormatConfig cfg, MatchMember m, int stations) {
    if (!cfg.isCyclingRound) return null;
    return cfg.targetProgress(
      m.hits,
      m.putts,
      madeMasks: m.masks,
      endAt: cfg.perPlayerStation
          ? null
          : cfg.isTimeLimit
          ? m.timeUpEnd
          : stations,
    );
  }

  /// A team's round runs to the station the match ended on, whatever the
  /// member's own putts would have given alone.
  TargetProgress _teamProgress(
    FormatConfig cfg,
    MatchSide side,
    int member,
    int stations,
  ) {
    final MatchMember m = side.members[member];
    return TargetProgress(
      points: cfg.isExactTarget
          ? cfg
                .exactWalk(
                  [
                    for (final MatchMember t in side.members)
                      (hits: t.hits, putts: t.putts, masks: t.masks),
                  ],
                  factor: side.factor,
                  limit: stations,
                )
                .memberPoints[member]
          : cfg.roundPoints(m.hits.take(stations).toList(), madeMasks: m.masks),
      entered: min(stations, m.putts.length),
      reachedAt: null,
      maxSequences: stations,
    );
  }

  /// Whether [m] played their round to its own end, so the result compares
  /// with other rounds. Reaching the target or the end of the Gauntlet is
  /// checked by [StationsStatsRound.from].
  bool _playedOut(FormatConfig cfg, MatchMember m, TargetProgress? progress) {
    if (cfg.isTimed && !m.timeFinal) return false;
    if (progress == null) {
      for (int s = 0; s < cfg.stations.length; s++) {
        if ((s < m.putts.length ? m.putts[s] : 0) < cfg.stations[s].putts) {
          return false;
        }
      }
      return true;
    }
    // The player still in when the other one went out could have gone on.
    if (cfg.isHorse) {
      return progress.eliminated || progress.entered >= cfg.maxSequences;
    }
    if (cfg.isTimeLimit || cfg.isByMakes) return progress.complete;
    return true;
  }
}
