import 'package:dgputt/models/cornhole_models.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/services/league/bracket_match_rule_service.dart';

class BracketMatchContextService {
  static bool isBracketNonCornhole(LeagueEventProvider provider) {
    return provider.eventType == EventType.bracket &&
        provider.eventFormat != EventFormat.cornhole;
  }

  static CornholeMatch? currentMatch({
    required LeagueEventProvider provider,
    required int roundIndex,
  }) {
    if (!isBracketNonCornhole(provider)) return null;
    final List<CornholeMatch> roundMatches =
        provider.matchesPerRound[roundIndex] ?? const <CornholeMatch>[];
    final String adminMatchId = provider.adminRegisterScoreMatchId.trim();
    if (provider.adminRegisterScoreView && adminMatchId.isNotEmpty) {
      for (final CornholeMatch match in roundMatches) {
        if ((match.id?.toString() ?? '') == adminMatchId) {
          return match;
        }
      }
    }

    final String? selfUid = provider.uid;
    if (selfUid == null || selfUid.isEmpty) return null;
    final String? selfPairId = provider.pairIdForUid(selfUid);
    for (final CornholeMatch match in roundMatches) {
      if (_sideHasParticipant(match.player1, selfUid, selfPairId) ||
          _sideHasParticipant(match.player2, selfUid, selfPairId)) {
        return match;
      }
    }
    return null;
  }

  /// The current match's result under the format's match rule (target
  /// score, HORSE, Survival, Time); null for Score or with no match.
  static BracketMatchRuleResult? ruleResult({
    required LeagueEventProvider provider,
    required int roundIndex,
  }) {
    if (provider.bracketMatchRuleCfg == null) return null;
    final CornholeMatch? match = currentMatch(
      provider: provider,
      roundIndex: roundIndex,
    );
    if (match == null) return null;
    return provider.bracketMatchRuleResult(
      Map<String, dynamic>.from(match.player1),
      Map<String, dynamic>.from(match.player2),
      roundIndex: roundIndex,
    );
  }

  /// A side's per-page list: [regulation] fitted to [tieBreakStart] pages,
  /// then [tieBreaks], so tie-break page i is at tieBreakStart + i.
  static List<int> withTieBreaks(
    List<int> regulation,
    List<int> tieBreaks,
    int tieBreakStart,
  ) {
    return <int>[
      for (int i = 0; i < tieBreakStart; i++)
        i < regulation.length ? regulation[i] : 0,
      ...tieBreaks,
    ];
  }

  static Map<String, dynamic>? sideForPlayer({
    required LeagueEventProvider provider,
    required int roundIndex,
    required LeaguePlayer player,
  }) {
    final CornholeMatch? match = currentMatch(
      provider: provider,
      roundIndex: roundIndex,
    );
    if (match == null) return null;
    if (_sideHasPlayer(match.player1, player)) return match.player1;
    if (_sideHasPlayer(match.player2, player)) return match.player2;
    return null;
  }

  static Map<String, dynamic>? memberForPlayer({
    required Map<String, dynamic>? side,
    required LeaguePlayer player,
  }) {
    if (side == null) return null;
    final String uid = player.uid ?? '';
    if (uid.isEmpty) return null;
    final dynamic members = side['members'];
    if (members is List) {
      for (final dynamic raw in members) {
        if (raw is! Map) continue;
        final Map<String, dynamic> m = Map<String, dynamic>.from(raw);
        if (m['uid']?.toString() == uid) return m;
      }
    }
    return null;
  }

  static List<int> intList(Map<String, dynamic>? side, String key) {
    if (side == null) return const <int>[];
    return ((side[key] as List?) ?? const <dynamic>[])
        .map((e) => int.tryParse('$e') ?? 0)
        .toList();
  }

  static bool _sideHasParticipant(
    Map<String, dynamic> sideRaw,
    String uid,
    String? pairId,
  ) {
    final String sideUid = sideRaw['uid']?.toString() ?? '';
    if (sideUid == uid || (pairId != null && sideUid == pairId)) {
      return true;
    }
    final dynamic members = sideRaw['members'];
    if (members is List) {
      for (final dynamic m in members) {
        if (m is! Map) continue;
        if (m['uid']?.toString() == uid) return true;
      }
    }
    return false;
  }

  static bool _sideHasPlayer(
    Map<String, dynamic> sideRaw,
    LeaguePlayer player,
  ) {
    final String uid = sideRaw['uid']?.toString() ?? '';
    if (uid == (player.uid ?? '') || uid == (player.pairId ?? '')) {
      return true;
    }
    final dynamic members = sideRaw['members'];
    if (members is List) {
      for (final dynamic m in members) {
        if (m is! Map) continue;
        if (m['uid']?.toString() == player.uid) return true;
      }
    }
    return false;
  }
}
