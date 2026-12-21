import 'package:dgputt/components/offline_banner.dart';
import 'package:dgputt/services/league/round_save_result.dart';
import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/models/round.dart';

import 'dart:math';

import 'package:dgputt/models/cornhole_models.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/services/league/bracket_view_service.dart';
import 'package:dgputt/services/league/bracket_match_context_service.dart';
import 'package:dgputt/services/league/bracket_match_rule_service.dart';
import 'package:dgputt/screens/league/views/event/views/register_score/components/register_score_scores.dart';
import 'package:dgputt/screens/league/views/event/views/register_score/components/station_info_button.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:dgputt/components/default_dialog.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';

class RegisterScoreView extends StatefulWidget {
  const RegisterScoreView({super.key});

  @override
  State<RegisterScoreView> createState() => _RegisterScoreViewState();
}

class _RegisterScoreViewState extends State<RegisterScoreView> {
  static const double _indicatorItemExtent = 28.0;
  List<String> dst = [];
  late int pageIndex;
  late PageController pageController;
  late int myGroup;
  late List<LeaguePlayer> playersInMyGroup;
  late LeagueEventProvider leagueEventProvider;
  late int regRound;
  late bool isFlex;
  late bool isStations; // whether current format is Stations
  late List<String>
  stationLabels; // labels derived from formatConfig (Stations only)
  late List<String> stationKeys; // technical keys S1, S2 ... (Stations only)
  late List<int> stationDistanceIdx; // distance indices from formatConfig
  late List<String> _baseStationLabels;
  late List<String> _baseStationKeys;
  late List<int> _baseStationDistanceIdx;
  late final ScrollController _indicatorController;
  static const int _adminAllGroup = -1;
  int _selectedGroup = _adminAllGroup;
  bool _teamAssignmentBlocked = false;

  /// Opened from the TD tools. The TD may still correct confirmed scores.
  late final bool _openedAsAdmin;

  /// This phone is confirming, so it closes the screen itself when done.
  bool _confirming = false;
  bool _leavingConfirmed = false;

  /// This phone's own confirm wasn't fully saved. The scores can count as
  /// confirmed all the same, with statistics still missing, so the screen
  /// stays open to confirm again.
  bool _mustConfirmAgain = false;

  bool get _isBracketNonCornhole =>
      leagueEventProvider.eventType == EventType.bracket &&
      leagueEventProvider.eventFormat != EventFormat.cornhole;

  bool _ensureTeamAssignedOrExit() {
    if (!leagueEventProvider.adminRegisterScoreView &&
        leagueEventProvider.isWaitingForGroup(
          leagueEventProvider.uid,
          leagueEventProvider.regRound,
        )) {
      return _blockAndExit('Waiting for the TD to add you to a group.');
    }
    final bool requiresTeam =
        leagueEventProvider.isDoubles &&
        !leagueEventProvider.adminRegisterScoreView;
    if (!requiresTeam) return true;
    final String? userId = leagueEventProvider.uid;
    final bool assigned =
        userId != null && leagueEventProvider.pairIdForUid(userId) != null;
    if (assigned) return true;
    return _blockAndExit('You need a team assignment before entering score.');
  }

  bool _blockAndExit(String message) {
    if (_teamAssignmentBlocked) return false;
    _teamAssignmentBlocked = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Plain Text so the SnackBar theme picks the readable colour.
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
      Navigator.of(context).maybePop();
    });
    return false;
  }

  /// What's on this screen is confirmed: the match in a bracket, otherwise
  /// the round of everyone in the group. Not while statistics are missing:
  /// confirming again adds them, on any phone.
  bool get _groupRoundSaved {
    if (_mustConfirmAgain) return false;
    if (!_isBracketNonCornhole) {
      return areRoundsSaved(playersInMyGroup, regRound) &&
          playersMissingStatistics(playersInMyGroup, regRound).isEmpty;
    }
    if (_currentBracketMatch()?.statsPending ?? false) return false;
    return _openedAsAdmin
        ? _currentBracketMatch()?.finished == true
        : leagueEventProvider.currentUserBracketMatchFinished(regRound);
  }

  /// Closes the screen, and any dialog on top of it, once someone else has
  /// confirmed the round. The event's results are right underneath. The TD
  /// stays, to correct scores.
  void _leaveIfConfirmed() {
    if (_openedAsAdmin || _confirming || _leavingConfirmed) return;
    if (!_groupRoundSaved) return;
    _leavingConfirmed = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ModalRoute<dynamic>? route = ModalRoute.of(context);
      // Already on its way out, e.g. the player just tapped back.
      if (route == null || !route.isActive) return;
      // Plain Text so the SnackBar theme picks the readable colour.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isBracketNonCornhole
                ? 'The match is confirmed'
                : 'Round ${regRound + 1} is confirmed',
          ),
        ),
      );
      Navigator.of(context)
        ..popUntil((Route<dynamic> r) => r == route)
        ..pop();
    });
  }

  /// Admin view: a player waiting for a group has no card to score on, so
  /// they are left out until the TD places them.
  bool _adminCanScorePlayer(LeaguePlayer player) {
    return !leagueEventProvider.isWaitingForGroup(player.uid, regRound);
  }

  LeaguePlayer? _findCurrentPlayer(LeagueEventProvider provider) {
    for (final player in provider.checkedInPlayers) {
      if (player.uid == provider.uid) {
        return player;
      }
    }
    return null;
  }

  int? _getGroupForCurrentRound(LeaguePlayer? player) {
    if (player == null || player.rounds == null) {
      return null;
    }

    final rounds = player.rounds!;
    if (regRound >= rounds.length) {
      return null;
    }

    return rounds[regRound].group;
  }

  // --- Per-sequence helpers ---
  // Ensure list has at least len elements (zero-pad)
  List<int> _ensureLen(List<int>? src, int len) {
    final List<int> base = List<int>.from(src ?? const <int>[]);
    if (base.length >= len) return base;
    return base..addAll(List<int>.filled(len - base.length, 0));
  }

  List<int> _rawPuttsPerSequence(LeaguePlayer player) {
    if (_isBracketNonCornhole) {
      final Map<String, dynamic>? side = _matchSideForPlayer(player);
      if (leagueEventProvider.isDoubles) {
        final Map<String, dynamic>? member =
            BracketMatchContextService.memberForPlayer(
              side: side,
              player: player,
            );
        if (member != null) {
          return BracketMatchContextService.intList(member, 'puttsPerSequence');
        }
      }
      return BracketMatchContextService.intList(side, 'puttsPerSequence');
    }
    if (player.rounds == null || regRound >= player.rounds!.length) {
      return const <int>[];
    }
    final List<dynamic>? pps = player.rounds![regRound].puttsPerSequence;
    if (pps == null) return const <int>[];
    return List<int>.from(pps);
  }

  List<int> _rawHitsPerSequence(LeaguePlayer player) {
    if (_isBracketNonCornhole) {
      final Map<String, dynamic>? side = _matchSideForPlayer(player);
      if (leagueEventProvider.isDoubles) {
        final Map<String, dynamic>? member =
            BracketMatchContextService.memberForPlayer(
              side: side,
              player: player,
            );
        if (member != null) {
          return BracketMatchContextService.intList(member, 'sequences');
        }
      }
      return BracketMatchContextService.intList(side, 'sequences');
    }
    if (player.rounds == null || regRound >= player.rounds!.length) {
      return const <int>[];
    }
    final List<dynamic>? seq = player.rounds![regRound].hitsPerSequence;
    if (seq == null) return const <int>[];
    return List<int>.from(seq);
  }

  List<int> _rawTieBreakPuttsPerSequence(LeaguePlayer player) {
    if (_isBracketNonCornhole) {
      final Map<String, dynamic>? side = _matchSideForPlayer(player);
      if (leagueEventProvider.isDoubles) {
        final Map<String, dynamic>? member =
            BracketMatchContextService.memberForPlayer(
              side: side,
              player: player,
            );
        if (member != null) {
          return BracketMatchContextService.intList(
            member,
            'tieBreakPuttsPerSequence',
          );
        }
      }
      return BracketMatchContextService.intList(
        side,
        'tieBreakPuttsPerSequence',
      );
    }
    return const <int>[];
  }

  List<int> _rawTieBreakHitsPerSequence(LeaguePlayer player) {
    if (_isBracketNonCornhole) {
      final Map<String, dynamic>? side = _matchSideForPlayer(player);
      if (leagueEventProvider.isDoubles) {
        final Map<String, dynamic>? member =
            BracketMatchContextService.memberForPlayer(
              side: side,
              player: player,
            );
        if (member != null) {
          return BracketMatchContextService.intList(
            member,
            'tieBreakSequences',
          );
        }
      }
      return BracketMatchContextService.intList(side, 'tieBreakSequences');
    }
    return const <int>[];
  }

  int _tieBreakWeight() {
    final List<int> weights = leagueEventProvider.stationWeights;
    if (weights.isEmpty) return 1;
    return weights.last <= 0 ? 1 : weights.last;
  }

  int _regulationScore(LeaguePlayer player) =>
      leagueEventProvider.weightedStationsScore(
        _rawHitsPerSequence(player),
        _rawMadeMasks(player),
      );

  /// Made-putt masks (bit 0 = first putt) for this round, if recorded.
  List<int>? _rawMadeMasks(LeaguePlayer player) {
    if (_isBracketNonCornhole) {
      Map<String, dynamic>? source = _matchSideForPlayer(player);
      if (leagueEventProvider.isDoubles) {
        source =
            BracketMatchContextService.memberForPlayer(
              side: source,
              player: player,
            ) ??
            source;
      }
      final List<int> masks = BracketMatchContextService.intList(
        source,
        'madePerSequence',
      );
      return masks.isEmpty ? null : masks;
    }
    if (player.rounds == null || regRound >= player.rounds!.length) {
      return null;
    }
    return player.rounds![regRound].madePerSequence;
  }

  int _totalScore(LeaguePlayer player) =>
      _regulationScore(player) +
      _rawTieBreakHitsPerSequence(player).fold<int>(0, (sum, v) => sum + v) *
          _tieBreakWeight();

  bool _isRegulationCompleteForPlayer(LeaguePlayer player) {
    final int baseCount = _baseStationDistanceIdx.length;
    if (baseCount <= 0) return false;
    final List<int> putts = _ensureLen(_rawPuttsPerSequence(player), baseCount);
    for (int i = 0; i < baseCount; i++) {
      if (putts[i] < _requiredPuttsAt(i)) return false;
    }
    return true;
  }

  bool _allDisplayedPlayersCompleteRegulation() {
    if (!_isBracketNonCornhole) return false;
    final int baseCount = _baseStationDistanceIdx.length;
    if (baseCount <= 0 || playersInMyGroup.isEmpty) return false;
    for (final player in playersInMyGroup) {
      final List<int> putts = _ensureLen(
        _rawPuttsPerSequence(player),
        baseCount,
      );
      for (int i = 0; i < baseCount; i++) {
        if (putts[i] < _requiredPuttsAt(i)) return false;
      }
    }
    return true;
  }

  List<Map<String, dynamic>> _doublesMatchSides() {
    if (!_isBracketNonCornhole || !leagueEventProvider.isDoubles) {
      return const <Map<String, dynamic>>[];
    }
    final CornholeMatch? match = _currentBracketMatch();
    if (match == null) return const <Map<String, dynamic>>[];
    return <Map<String, dynamic>>[
      Map<String, dynamic>.from(match.player1),
      Map<String, dynamic>.from(match.player2),
    ];
  }

  bool _isBracketMatchDecidedNow() {
    if (!_isBracketNonCornhole) return false;
    final BracketMatchRuleResult? rule = _matchRule;
    if (rule != null) return rule.finished;
    if (leagueEventProvider.isDoubles) {
      final List<Map<String, dynamic>> sides = _doublesMatchSides();
      final int baseCount = _baseStationDistanceIdx.length;
      if (sides.length != 2 || baseCount <= 0) return false;

      bool regulationComplete(Map<String, dynamic> side) {
        final List<int> putts = _ensureLen(
          BracketMatchContextService.intList(side, 'puttsPerSequence'),
          baseCount,
        );
        for (int i = 0; i < baseCount; i++) {
          if (putts[i] < _requiredPuttsAt(i)) return false;
        }
        return true;
      }

      if (!regulationComplete(sides[0]) || !regulationComplete(sides[1])) {
        return false;
      }

      final int regA = leagueEventProvider.weightedStationsScore(
        BracketMatchContextService.intList(sides[0], 'sequences'),
      );
      final int regB = leagueEventProvider.weightedStationsScore(
        BracketMatchContextService.intList(sides[1], 'sequences'),
      );
      if (regA != regB) return true;

      final List<int> tbHitsA = BracketMatchContextService.intList(
        sides[0],
        'tieBreakSequences',
      );
      final List<int> tbHitsB = BracketMatchContextService.intList(
        sides[1],
        'tieBreakSequences',
      );
      final List<int> tbPuttsA = BracketMatchContextService.intList(
        sides[0],
        'tieBreakPuttsPerSequence',
      );
      final List<int> tbPuttsB = BracketMatchContextService.intList(
        sides[1],
        'tieBreakPuttsPerSequence',
      );
      final int tieBreakLen = max(
        max(tbHitsA.length, tbPuttsA.length),
        max(tbHitsB.length, tbPuttsB.length),
      );
      if (tieBreakLen <= 0) return false;

      final int totalA = int.tryParse('${sides[0]['score'] ?? 0}') ?? 0;
      final int totalB = int.tryParse('${sides[1]['score'] ?? 0}') ?? 0;
      if (totalA == totalB) return false;

      final int weight = _tieBreakWeight();
      final int requiredTieBreakPutts = _requiredPuttsAt(baseCount);
      final int lastIdx = tieBreakLen - 1;
      final int puttsALast = lastIdx < tbPuttsA.length ? tbPuttsA[lastIdx] : 0;
      final int puttsBLast = lastIdx < tbPuttsB.length ? tbPuttsB[lastIdx] : 0;
      if (puttsALast >= requiredTieBreakPutts &&
          puttsBLast >= requiredTieBreakPutts) {
        return true;
      }

      final int remainingA = max(0, requiredTieBreakPutts - puttsALast);
      final int remainingB = max(0, requiredTieBreakPutts - puttsBLast);
      final int maxReachableA = totalA + remainingA * weight;
      final int maxReachableB = totalB + remainingB * weight;
      return totalA > maxReachableB || totalB > maxReachableA;
    }
    if (playersInMyGroup.length != 2) return false;
    final LeaguePlayer playerA = playersInMyGroup[0];
    final LeaguePlayer playerB = playersInMyGroup[1];
    if (!_isRegulationCompleteForPlayer(playerA) ||
        !_isRegulationCompleteForPlayer(playerB)) {
      return false;
    }

    final int regA = _regulationScore(playerA);
    final int regB = _regulationScore(playerB);
    if (regA != regB) return true;

    final List<int> tbHitsA = _rawTieBreakHitsPerSequence(playerA);
    final List<int> tbHitsB = _rawTieBreakHitsPerSequence(playerB);
    final List<int> tbPuttsA = _rawTieBreakPuttsPerSequence(playerA);
    final List<int> tbPuttsB = _rawTieBreakPuttsPerSequence(playerB);
    final int tieBreakLen = max(
      max(tbHitsA.length, tbPuttsA.length),
      max(tbHitsB.length, tbPuttsB.length),
    );
    if (tieBreakLen <= 0) return false;

    final int weight = _tieBreakWeight();
    final int totalA =
        regA + tbHitsA.fold<int>(0, (sum, v) => sum + v) * weight;
    final int totalB =
        regB + tbHitsB.fold<int>(0, (sum, v) => sum + v) * weight;
    if (totalA == totalB) return false;

    final int requiredTieBreakPutts = _requiredPuttsAt(
      _baseStationDistanceIdx.length,
    );
    final int lastIdx = tieBreakLen - 1;
    final int puttsALast = lastIdx < tbPuttsA.length ? tbPuttsA[lastIdx] : 0;
    final int puttsBLast = lastIdx < tbPuttsB.length ? tbPuttsB[lastIdx] : 0;
    if (puttsALast >= requiredTieBreakPutts &&
        puttsBLast >= requiredTieBreakPutts) {
      return true;
    }

    final int remainingA = max(0, requiredTieBreakPutts - puttsALast);
    final int remainingB = max(0, requiredTieBreakPutts - puttsBLast);
    final int maxReachableA = totalA + remainingA * weight;
    final int maxReachableB = totalB + remainingB * weight;
    return totalA > maxReachableB || totalB > maxReachableA;
  }

  bool get _tieBreakLocked {
    if (!_isBracketNonCornhole || playersInMyGroup.isEmpty) return false;
    if (leagueEventProvider.isDoubles) {
      for (final side in _doublesMatchSides()) {
        final List<int> tbPutts = BracketMatchContextService.intList(
          side,
          'tieBreakPuttsPerSequence',
        );
        final List<int> tbHits = BracketMatchContextService.intList(
          side,
          'tieBreakSequences',
        );
        if (tbPutts.any((v) => v > 0) || tbHits.any((v) => v > 0)) {
          return true;
        }
      }
      return false;
    }
    for (final player in playersInMyGroup) {
      final List<int> tbPutts = _rawTieBreakPuttsPerSequence(player);
      final List<int> tbHits = _rawTieBreakHitsPerSequence(player);
      if (tbPutts.any((v) => v > 0) || tbHits.any((v) => v > 0)) {
        return true;
      }
    }
    return false;
  }

  bool _isTieBreakPageIndex(int index) =>
      !_isTargetRound && index >= _tieBreakStart;

  int _tieBreakIndexForPage(int index) => index - _tieBreakStart;

  int _tieBreakLockMinPage() {
    final int firstTieBreak = _tieBreakStart;
    if (leagueEventProvider.isDoubles) {
      int latestStarted = -1;
      for (final side in _doublesMatchSides()) {
        final List<int> tbPutts = BracketMatchContextService.intList(
          side,
          'tieBreakPuttsPerSequence',
        );
        final List<int> tbHits = BracketMatchContextService.intList(
          side,
          'tieBreakSequences',
        );
        final int len = tbPutts.length > tbHits.length
            ? tbPutts.length
            : tbHits.length;
        for (int i = 0; i < len; i++) {
          final int p = i < tbPutts.length ? tbPutts[i] : 0;
          final int h = i < tbHits.length ? tbHits[i] : 0;
          if (p > 0 || h > 0) {
            if (i > latestStarted) latestStarted = i;
          }
        }
      }
      return latestStarted >= 0 ? firstTieBreak + latestStarted : firstTieBreak;
    }
    int latestStarted = -1;
    for (final player in playersInMyGroup) {
      final List<int> tbPutts = _rawTieBreakPuttsPerSequence(player);
      final List<int> tbHits = _rawTieBreakHitsPerSequence(player);
      final int len = tbPutts.length > tbHits.length
          ? tbPutts.length
          : tbHits.length;
      for (int i = 0; i < len; i++) {
        final int p = i < tbPutts.length ? tbPutts[i] : 0;
        final int h = i < tbHits.length ? tbHits[i] : 0;
        if (p > 0 || h > 0) {
          if (i > latestStarted) latestStarted = i;
        }
      }
    }
    return latestStarted >= 0 ? firstTieBreak + latestStarted : firstTieBreak;
  }

  bool get _isTargetRound => leagueEventProvider.isTargetRound;

  /// Bracket match under a match rule (target score, HORSE, Survival,
  /// Time); null for Score and outside brackets.
  BracketMatchRuleResult? get _matchRule => _isBracketNonCornhole
      ? BracketMatchContextService.ruleResult(
          provider: leagueEventProvider,
          roundIndex: regRound,
        )
      : null;

  /// First tie-break page: after the station a match rule's regulation
  /// ended on, otherwise after the stations.
  int get _tieBreakStart =>
      _matchRule?.regulation.stations ?? _baseStationDistanceIdx.length;

  /// Stations repeat (target score, HORSE, Survival), events and brackets.
  bool get _repeats => leagueEventProvider.stationsRepeat;

  Round? _roundFor(LeaguePlayer player) {
    final List<Round>? rounds = player.rounds;
    if (rounds == null || regRound < 0 || regRound >= rounds.length) {
      return null;
    }
    return rounds[regRound];
  }

  TargetProgress? _progressFor(LeaguePlayer player) =>
      leagueEventProvider.targetProgressFor(_roundFor(player));

  /// In a target round, true when [player] is already done before station
  /// page [page] (target reached or lap limit used up).
  bool _doneBefore(LeaguePlayer player, int page) =>
      _progressFor(player)?.isDoneBefore(page) ?? false;

  /// Target round: every station once, then as many more as the group's
  /// furthest player still needs (within the lap limit).
  int _targetVisibleCount() {
    // Once anyone in the event reached the target, the round ends on that
    // station for everyone.
    if (playersInMyGroup.isNotEmpty) {
      final int? end = leagueEventProvider.groupEndFor(
        playersInMyGroup.first,
        regRound,
      );
      // Time limit: that's the first player's own clock, not everyone's.
      if (end != null && !leagueEventProvider.isTimeLimitRound) return end;
    }
    int count = _baseStationDistanceIdx.length;
    for (final player in playersInMyGroup) {
      final int show = _progressFor(player)?.stationsToShow ?? 0;
      if (show > count) count = show;
    }
    return count;
  }

  int _visibleStationCount() {
    final int baseCount = _baseStationDistanceIdx.length;
    if (_isTargetRound) return _targetVisibleCount();
    if (!_isBracketNonCornhole) return baseCount;
    final BracketMatchRuleResult? rule = _matchRule;
    if (rule != null) return max(1, rule.pages);
    if (leagueEventProvider.isDoubles) {
      final List<Map<String, dynamic>> sides = _doublesMatchSides();
      if (sides.length != 2 || baseCount <= 0) return baseCount;

      bool allComplete = true;
      for (final side in sides) {
        final List<int> putts = _ensureLen(
          BracketMatchContextService.intList(side, 'puttsPerSequence'),
          baseCount,
        );
        for (int i = 0; i < baseCount; i++) {
          if (putts[i] < _requiredPuttsAt(i)) {
            allComplete = false;
            break;
          }
        }
        if (!allComplete) break;
      }
      if (!allComplete) return baseCount;

      final int scoreA = leagueEventProvider.weightedStationsScore(
        BracketMatchContextService.intList(sides[0], 'sequences'),
      );
      final int scoreB = leagueEventProvider.weightedStationsScore(
        BracketMatchContextService.intList(sides[1], 'sequences'),
      );
      if (scoreA != scoreB) return baseCount;

      int maxTieBreak = 0;
      for (final side in sides) {
        final int len = BracketMatchContextService.intList(
          side,
          'tieBreakPuttsPerSequence',
        ).length;
        if (len > maxTieBreak) maxTieBreak = len;
      }
      if (maxTieBreak == 0) return baseCount + 1;

      bool allTieBreakComplete = true;
      for (final side in sides) {
        final List<int> putts = _ensureLen(
          BracketMatchContextService.intList(side, 'tieBreakPuttsPerSequence'),
          maxTieBreak,
        );
        for (int i = 0; i < maxTieBreak; i++) {
          if (putts[i] < _requiredPuttsAt(baseCount + i)) {
            allTieBreakComplete = false;
            break;
          }
        }
        if (!allTieBreakComplete) break;
      }
      if (!allTieBreakComplete) return baseCount + maxTieBreak;

      final int totalA = int.tryParse('${sides[0]['score'] ?? 0}') ?? 0;
      final int totalB = int.tryParse('${sides[1]['score'] ?? 0}') ?? 0;
      return totalA == totalB
          ? baseCount + maxTieBreak + 1
          : baseCount + maxTieBreak;
    }
    if (playersInMyGroup.length != 2 || baseCount <= 0) {
      return baseCount;
    }
    bool allComplete = true;
    for (final player in playersInMyGroup) {
      final List<int> putts = _ensureLen(
        _rawPuttsPerSequence(player),
        baseCount,
      );
      for (int i = 0; i < baseCount; i++) {
        if (putts[i] != _requiredPuttsAt(i)) {
          allComplete = false;
          break;
        }
      }
      if (!allComplete) break;
    }
    if (!allComplete) return baseCount;

    final int scoreA = _regulationScore(playersInMyGroup[0]);
    final int scoreB = _regulationScore(playersInMyGroup[1]);
    if (scoreA != scoreB) return baseCount;

    int maxTieBreak = 0;
    for (final player in playersInMyGroup) {
      final int len = _rawTieBreakPuttsPerSequence(player).length;
      if (len > maxTieBreak) maxTieBreak = len;
    }
    if (maxTieBreak == 0) return baseCount + 1;

    bool allTieBreakComplete = true;
    for (final player in playersInMyGroup) {
      final List<int> putts = _ensureLen(
        _rawTieBreakPuttsPerSequence(player),
        maxTieBreak,
      );
      for (int i = 0; i < maxTieBreak; i++) {
        if (putts[i] != _requiredPuttsAt(baseCount + i)) {
          allTieBreakComplete = false;
          break;
        }
      }
      if (!allTieBreakComplete) break;
    }
    if (!allTieBreakComplete) return baseCount + maxTieBreak;

    return _totalScore(playersInMyGroup[0]) == _totalScore(playersInMyGroup[1])
        ? baseCount + maxTieBreak + 1
        : baseCount + maxTieBreak;
  }

  int _distanceIndexAt(int page) {
    if (_baseStationDistanceIdx.isEmpty) return 0;
    // Tie-breaks are played on the last station.
    if (_isTieBreakPageIndex(page)) return _baseStationDistanceIdx.last;
    if (_repeats) {
      return _baseStationDistanceIdx[page % _baseStationDistanceIdx.length];
    }
    final int idx = page < _baseStationDistanceIdx.length
        ? page
        : _baseStationDistanceIdx.length - 1;
    return _baseStationDistanceIdx[idx];
  }

  String _stationKeyAt(int page) {
    if (_baseStationKeys.isEmpty) return '';
    final bool tieBreak = _isTieBreakPageIndex(page);
    // Gauntlet and Score by makes: a page per attempt from the first; each
    // player's station shows by their name.
    if (!tieBreak && leagueEventProvider.ownStationRound) {
      return 'Attempt ${page + 1}';
    }
    if (!tieBreak && page < _baseStationKeys.length) {
      return _baseStationKeys[page];
    }
    if (!tieBreak && _repeats) {
      final int n = _baseStationKeys.length;
      return '${_baseStationKeys[page % n]} · Lap ${page ~/ n + 1}';
    }
    final String last = _baseStationKeys.last;
    final int extra = tieBreak
        ? _tieBreakIndexForPage(page) + 1
        : page - _baseStationKeys.length + 1;
    return last.isEmpty ? 'TB$extra' : '$last TB$extra';
  }

  CornholeMatch? _currentBracketMatch() {
    return BracketMatchContextService.currentMatch(
      provider: leagueEventProvider,
      roundIndex: regRound,
    );
  }

  Map<String, dynamic>? _matchSideForPlayer(LeaguePlayer player) {
    return BracketMatchContextService.sideForPlayer(
      provider: leagueEventProvider,
      roundIndex: regRound,
      player: player,
    );
  }

  List<LeaguePlayer> _groupDoublesPlayers(List<LeaguePlayer> source) {
    final bool doublesNonCornhole =
        leagueEventProvider.isDoubles &&
        leagueEventProvider.eventFormat != EventFormat.cornhole;
    if (!doublesNonCornhole) {
      return source;
    }
    final CornholeMatch? match = _currentBracketMatch();
    if (match == null) {
      final List<LeaguePlayer> out = List<LeaguePlayer>.from(source);
      out.sort((a, b) {
        final String teamA = (a.pairId ?? a.uid ?? '').toLowerCase();
        final String teamB = (b.pairId ?? b.uid ?? '').toLowerCase();
        if (teamA != teamB) return teamA.compareTo(teamB);
        final String nameA = (a.displayName ?? a.uid ?? '').toLowerCase();
        final String nameB = (b.displayName ?? b.uid ?? '').toLowerCase();
        return nameA.compareTo(nameB);
      });
      final Set<String> seen = <String>{};
      final List<LeaguePlayer> deduped = <LeaguePlayer>[];
      for (final p in out) {
        final String uid = p.uid ?? '';
        if (uid.isEmpty || seen.contains(uid)) continue;
        seen.add(uid);
        deduped.add(p);
      }
      return deduped;
    }

    final String side1Uid = match.player1['uid']?.toString() ?? '';
    final String side2Uid = match.player2['uid']?.toString() ?? '';
    final List<LeaguePlayer> out = List<LeaguePlayer>.from(source);
    out.sort((a, b) {
      String sideUidOf(LeaguePlayer p) =>
          _matchSideForPlayer(p)?['uid']?.toString() ?? p.pairId ?? '';
      int rankOf(String sideUid) {
        if (sideUid == side1Uid) return 0;
        if (sideUid == side2Uid) return 1;
        return 2;
      }

      final int rankA = rankOf(sideUidOf(a));
      final int rankB = rankOf(sideUidOf(b));
      if (rankA != rankB) return rankA.compareTo(rankB);
      final String nameA = (a.displayName ?? a.uid ?? '').toLowerCase();
      final String nameB = (b.displayName ?? b.uid ?? '').toLowerCase();
      return nameA.compareTo(nameB);
    });

    final Set<String> seen = <String>{};
    final List<LeaguePlayer> deduped = <LeaguePlayer>[];
    for (final p in out) {
      final String uid = p.uid ?? '';
      if (uid.isEmpty || seen.contains(uid)) continue;
      seen.add(uid);
      deduped.add(p);
    }
    return deduped;
  }

  List<int> _matchPuttsPerSequence(LeaguePlayer player) {
    final int visibleCount = _visibleStationCount();
    final List<int> combined = BracketMatchContextService.withTieBreaks(
      _rawPuttsPerSequence(player),
      _rawTieBreakPuttsPerSequence(player),
      _tieBreakStart,
    );
    return _ensureLen(combined, visibleCount);
  }

  int _pagePuttsForPlayer(LeaguePlayer player, int index) {
    if (_isBracketNonCornhole && _isTieBreakPageIndex(index)) {
      final List<int> seq = _rawTieBreakPuttsPerSequence(player);
      final int tbIndex = _tieBreakIndexForPage(index);
      return (tbIndex >= 0 && tbIndex < seq.length) ? seq[tbIndex] : 0;
    }
    final List<int> seq = _isBracketNonCornhole
        ? _rawPuttsPerSequence(player)
        : (() {
            if (player.rounds == null || regRound >= player.rounds!.length) {
              return const <int>[];
            }
            final List<dynamic>? pps =
                player.rounds![regRound].puttsPerSequence;
            if (pps == null) return const <int>[];
            return List<int>.from(pps);
          })();
    return (index >= 0 && index < seq.length) ? seq[index] : 0;
  }

  /// True when [player] doesn't putt at station page [page]: in a target,
  /// HORSE or Survival round they're done before it, or their doubles
  /// partner put the team out on it before they putted.
  bool _skipsStation(LeaguePlayer player, int page) {
    if (_doneBefore(player, page)) return true;
    return _progressFor(player)?.stopAt == page + 1 &&
        _pagePuttsForPlayer(player, page) == 0;
  }

  /// True when [player] has finished station page [page]: all its putts
  /// in. Survival's putts vary per player (a putt per miss, or the putts
  /// left), so anything entered there counts.
  bool _playerDoneAt(LeaguePlayer player, int page) {
    final int putts = _pagePuttsForPlayer(player, page);
    if (leagueEventProvider.variablePuttsScoring &&
        !_isTieBreakPageIndex(page)) {
      return putts > 0;
    }
    final int required = _requiredPuttsAt(page);
    return required > 0 && putts >= required;
  }

  bool _hasMissingScoresAt(int stationIndex) {
    if (stationIndex < 0) return false;
    for (final player in playersInMyGroup) {
      if (_skipsStation(player, stationIndex)) continue;
      if (!_playerDoneAt(player, stationIndex)) return true;
    }
    return false;
  }

  Future<bool> _confirmSkipWithMissingScores() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: AppText.heading2('Missing scores', fontWeight: FontWeight.bold),
        content: AppText.body(
          'Some players have not been scored on this station. Do you want to proceed to the next station?',
        ),
        actions: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppButton.ghost(
                label: 'Back to scoring',
                onPressed: () => Navigator.of(ctx).pop(false),
              ),
              const VerticalGap.small(),
              AppButton.primary(
                label: 'Proceed',
                onPressed: () => Navigator.of(ctx).pop(true),
              ),
            ],
          ),
        ],
      ),
    );
    return result ?? false;
  }

  // Required putts for a given station index (safe)
  int _requiredPuttsAt(int station) {
    final list = leagueEventProvider.requiredPuttsPerStation;
    if (list.isEmpty) return 0;
    if (_isTieBreakPageIndex(station)) return list.last;
    if (_repeats) {
      return list[leagueEventProvider.stationIndexForSequence(station) %
          list.length];
    }
    if (station >= 0 && station < list.length) return list[station];
    return list.last;
  }

  void updatePageIndex(dynamic newPageIndex) {
    setState(() {
      pageIndex = newPageIndex;
    });
    _scheduleIndicatorAlignment(newPageIndex);
    setInitialPlayerIndex();
  }

  bool allPlayersHaveRequiredPutts(int index, List<List<int>> allPutts) {
    final int required = _requiredPuttsAt(index);
    if (required <= 0) return false;
    // Survival's putts vary per player, so anything entered completes it.
    final bool survival =
        leagueEventProvider.variablePuttsScoring &&
        !_isTieBreakPageIndex(index);
    return allPutts.every(
      (putts) =>
          index < putts.length &&
          (survival ? putts[index] > 0 : putts[index] == required),
    );
  }

  List<int> _availableGroups() {
    final Set<int> groups = {};
    for (final player in leagueEventProvider.checkedInPlayers) {
      final rounds = player.rounds;
      if (rounds == null || regRound >= rounds.length) continue;
      final int? g = rounds[regRound].group;
      if (g != null && g > 0) {
        groups.add(g);
      }
    }
    final List<int> sorted = groups.toList()..sort();
    return sorted;
  }

  int _nextGroup(int? current) {
    final groups = _availableGroups();
    final List<int> options = [_adminAllGroup, ...groups];
    if (options.isEmpty) return _adminAllGroup;
    final idx = options.indexOf(current ?? _adminAllGroup);
    if (idx == -1 || idx >= options.length - 1) return options.first;
    return options[idx + 1];
  }

  int _prevGroup(int? current) {
    final groups = _availableGroups();
    final List<int> options = [_adminAllGroup, ...groups];
    if (options.isEmpty) return _adminAllGroup;
    final idx = options.indexOf(current ?? _adminAllGroup);
    if (idx <= 0) return options.last;
    return options[idx - 1];
  }

  List<LeaguePlayer> _playersForCurrentBracketMatch() {
    final String? selfUid = leagueEventProvider.uid;
    if (selfUid == null || selfUid.isEmpty) return <LeaguePlayer>[];
    final String? selfPairId = leagueEventProvider.pairIdForUid(selfUid);
    final List<CornholeMatch> roundMatches =
        leagueEventProvider.matchesPerRound[regRound] ??
        const <CornholeMatch>[];
    if (roundMatches.isEmpty) return <LeaguePlayer>[];

    bool sideHasSelf(Map<String, dynamic> sideRaw) {
      final String uid = sideRaw['uid']?.toString() ?? '';
      if (uid == selfUid || (selfPairId != null && uid == selfPairId)) {
        return true;
      }
      final dynamic members = sideRaw['members'];
      if (members is List) {
        for (final dynamic m in members) {
          if (m is! Map) continue;
          final String muid = m['uid']?.toString() ?? '';
          if (muid == selfUid) return true;
        }
      }
      return false;
    }

    CornholeMatch? targetMatch;
    for (final CornholeMatch m in roundMatches) {
      if (sideHasSelf(m.player1) || sideHasSelf(m.player2)) {
        targetMatch = m;
        break;
      }
    }
    if (targetMatch == null) return <LeaguePlayer>[];

    final Set<String> participantKeys = <String>{};
    void collectFromSide(Map<String, dynamic> sideRaw) {
      final String uid = sideRaw['uid']?.toString() ?? '';
      if (uid.isNotEmpty && uid != 'BYE') {
        participantKeys.add(uid);
      }
      final dynamic members = sideRaw['members'];
      if (members is List) {
        for (final dynamic m in members) {
          if (m is! Map) continue;
          final String muid = m['uid']?.toString() ?? '';
          if (muid.isNotEmpty && muid != 'BYE') {
            participantKeys.add(muid);
          }
        }
      }
    }

    collectFromSide(targetMatch.player1);
    collectFromSide(targetMatch.player2);

    if (participantKeys.isEmpty) return <LeaguePlayer>[];

    return leagueEventProvider.checkedInPlayers.where((player) {
      final String uid = player.uid ?? '';
      if (uid.isEmpty) return false;
      if (participantKeys.contains(uid)) return true;
      final String? pairId = player.pairId;
      if (pairId != null &&
          pairId.isNotEmpty &&
          participantKeys.contains(pairId)) {
        return true;
      }
      return false;
    }).toList();
  }

  List<LeaguePlayer> _playersForAdminBracketMatch() {
    final CornholeMatch? targetMatch = _currentBracketMatch();
    if (targetMatch == null) return <LeaguePlayer>[];

    final Set<String> participantKeys = <String>{};

    void collectFromSide(Map<String, dynamic> sideRaw) {
      final String uid = sideRaw['uid']?.toString() ?? '';
      if (uid.isNotEmpty && uid != 'BYE') {
        participantKeys.add(uid);
      }
      final dynamic members = sideRaw['members'];
      if (members is List) {
        for (final dynamic m in members) {
          if (m is! Map) continue;
          final String muid = m['uid']?.toString() ?? '';
          if (muid.isNotEmpty && muid != 'BYE') {
            participantKeys.add(muid);
          }
        }
      }
    }

    collectFromSide(targetMatch.player1);
    collectFromSide(targetMatch.player2);
    if (participantKeys.isEmpty) return <LeaguePlayer>[];

    List<LeaguePlayer> filterPlayers(List<LeaguePlayer> roster) {
      return roster.where((player) {
        final String uid = player.uid ?? '';
        if (uid.isEmpty) return false;
        if (participantKeys.contains(uid)) return true;
        final String? pairId = player.pairId;
        return pairId != null &&
            pairId.isNotEmpty &&
            participantKeys.contains(pairId);
      }).toList();
    }

    final List<LeaguePlayer> checkedIn = filterPlayers(
      leagueEventProvider.checkedInPlayers,
    );
    if (checkedIn.isNotEmpty) return checkedIn;
    return filterPlayers(leagueEventProvider.players);
  }

  String _bracketRoundTitle() {
    final List<int> roundIndexes =
        leagueEventProvider.matchesPerRound.keys.toList()..sort();
    final int totalRounds = roundIndexes.isNotEmpty ? roundIndexes.length : 1;
    final String base = BracketViewService.stageLabelShort(
      regRound.clamp(0, totalRounds - 1),
      totalRounds,
    );
    if (!_isTieBreakPageIndex(pageIndex)) return base;
    final int tieBreakNumber = _tieBreakIndexForPage(pageIndex) + 1;
    return '$base | Tie-break $tieBreakNumber';
  }

  void setInitialPageIndex() {
    final currentPlayer = _findCurrentPlayer(leagueEventProvider);

    if (leagueEventProvider.adminRegisterScoreView && _isBracketNonCornhole) {
      playersInMyGroup = _playersForAdminBracketMatch();
      myGroup = 1;
    } else if (leagueEventProvider.adminRegisterScoreView) {
      final groups = _availableGroups();
      final List<int> options = [_adminAllGroup, ...groups];
      final int preferredGroup = leagueEventProvider.adminRegisterScoreGroup;
      if (preferredGroup > 0 && options.contains(preferredGroup)) {
        _selectedGroup = preferredGroup;
      } else if (!options.contains(_selectedGroup)) {
        _selectedGroup = _adminAllGroup;
      }
      myGroup = _selectedGroup == _adminAllGroup ? 1 : _selectedGroup;
      // Only include players in the selected group (or all if none selected)
      playersInMyGroup = leagueEventProvider.checkedInPlayers.where((player) {
        if (_selectedGroup == _adminAllGroup) {
          return _adminCanScorePlayer(player);
        }
        final rounds = player.rounds;
        if (rounds == null || regRound >= rounds.length) return false;
        return rounds[regRound].group == _selectedGroup;
      }).toList();
    } else if (_isBracketNonCornhole) {
      playersInMyGroup = _playersForCurrentBracketMatch();
    } else if (!(leagueEventProvider.activeEvent?.allowsGrouping ?? false)) {
      // No grouping: include current player (and teammate for doubles non-cornhole)
      final String? selfUid = leagueEventProvider.uid;
      final bool includeMate =
          leagueEventProvider.isDoubles &&
          leagueEventProvider.eventFormat != EventFormat.cornhole;
      final String? mateUid = includeMate
          ? leagueEventProvider.pairMateForUid(selfUid)?.uid
          : null;
      playersInMyGroup = leagueEventProvider.checkedInPlayers.where((player) {
        if (player.uid == selfUid) return true;
        if (includeMate && mateUid != null && player.uid == mateUid) {
          return true;
        }
        return false;
      }).toList();
    } else {
      final group = _getGroupForCurrentRound(currentPlayer);
      if (group == null) {
        myGroup = 1;
        playersInMyGroup = [];
      } else {
        myGroup = group;
        playersInMyGroup = leagueEventProvider.checkedInPlayers
            .where(
              (player) =>
                  player.rounds != null &&
                  regRound < player.rounds!.length &&
                  player.rounds![regRound].group == myGroup,
            )
            .toList();
      }
    }
    playersInMyGroup = _groupDoublesPlayers(playersInMyGroup);

    pageIndex = 0; // Default value

    List<List<int>> allPlayersPutts = [];

    for (var player in playersInMyGroup) {
      final List<int> seq = _isBracketNonCornhole
          ? _matchPuttsPerSequence(player)
          : (() {
              if (player.rounds == null || regRound >= player.rounds!.length) {
                return List<int>.filled(
                  leagueEventProvider.requiredPuttsPerStation.length,
                  0,
                );
              }
              final List<dynamic>? pps =
                  player.rounds![regRound].puttsPerSequence;
              if (pps == null) {
                return List<int>.filled(
                  leagueEventProvider.requiredPuttsPerStation.length,
                  0,
                );
              }
              return _ensureLen(
                List<int>.from(pps),
                leagueEventProvider.requiredPuttsPerStation.length,
              );
            })();
      allPlayersPutts.add(seq);
    }

    if (leagueEventProvider.isTimeLimitRound) {
      // Time limit: open on whoever is part-way through (else the next one
      // yet to start), at their next station.
      int scored(List<int> seq) {
        int k = 0;
        while (k < seq.length && seq[k] > 0) {
          k++;
        }
        return k;
      }

      int? partWay;
      int? notStarted;
      for (int i = 0; i < playersInMyGroup.length; i++) {
        final List<int> seq = allPlayersPutts[i];
        final int? end = leagueEventProvider.timeLimitEndFor(
          _roundFor(playersInMyGroup[i]),
        );
        if (end != null && scored(seq) >= end) continue;
        if (scored(seq) > 0) {
          partWay ??= i;
        } else {
          notStarted ??= i;
        }
      }
      final int? player = partWay ?? notStarted;
      _pendingContinuousPlayer = player ?? 0;
      pageIndex = player == null
          ? max(0, _visibleStationCount() - 1)
          : min(
              scored(allPlayersPutts[player]),
              max(0, _visibleStationCount() - 1),
            );
    } else if (_continuousFlow) {
      // Continuous time: one player plays every station in one go. Open on
      // whoever is part-way through (else the next one yet to start), at
      // their next station.
      // Regulation stations only: bracket tie-breaks aren't timed.
      final int count = min(
        _visibleStationCount(),
        leagueEventProvider.requiredPuttsPerStation.length,
      );
      int firstEmpty(List<int> seq) {
        for (int i = 0; i < count; i++) {
          if (i >= seq.length || seq[i] == 0) return i;
        }
        return count;
      }

      int? partWay;
      int? notStarted;
      for (int i = 0; i < allPlayersPutts.length; i++) {
        final int next = firstEmpty(allPlayersPutts[i]);
        if (next >= count) continue;
        if (next > 0) {
          partWay ??= i;
        } else {
          notStarted ??= i;
        }
      }
      final int? player = partWay ?? notStarted;
      _pendingContinuousPlayer = player ?? 0;
      pageIndex = player == null
          ? max(0, count - 1)
          : firstEmpty(allPlayersPutts[player]);
    } else if (_isTargetRound) {
      // First station someone still has to play; the last one when the
      // whole group is done.
      int? next;
      for (final player in playersInMyGroup) {
        final TargetProgress? p = _progressFor(player);
        if (p == null || p.complete) continue;
        if (next == null || p.entered < next) next = p.entered;
      }
      pageIndex = next ?? max(0, _visibleStationCount() - 1);
    } else
    // Minimal guard to prevent StateError for empty list
    if (allPlayersPutts.isNotEmpty) {
      final int minLength = allPlayersPutts.map((e) => e.length).reduce(min);
      final int limit = min(minLength, _visibleStationCount());
      int lastFilled = -1;
      for (int i = 0; i < limit; i++) {
        if (allPlayersHaveRequiredPutts(i, allPlayersPutts)) {
          lastFilled = i;
        } else {
          break; // stop at first incomplete station
        }
      }
      if (lastFilled >= 0) {
        // If everything is filled, stay on the last station; else go to first incomplete.
        pageIndex = (lastFilled == limit - 1) ? lastFilled : lastFilled + 1;
      }
    }

    final int targetPage = _wrapIndex(pageIndex);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (pageController.hasClients) {
        pageController.jumpToPage(targetPage);
      }
    });
    _scheduleIndicatorAlignment(pageIndex, jump: true);
  }

  /// Player [setInitialPageIndex] chose to open on in continuous time.
  int? _pendingContinuousPlayer;

  /// Continuous time: each player plays all their stations before the
  /// next one starts, in a group or a bracket match alike.
  bool get _continuousFlow => leagueEventProvider.isContinuousTime;

  void setInitialPlayerIndex() {
    if (playersInMyGroup.isEmpty) {
      leagueEventProvider.activePlayerIndex = 0;
      return;
    }
    if (_continuousFlow) {
      // The active player follows their own stations, so changing page
      // keeps them; only opening the view (or another group) picks one.
      final int? pending = _pendingContinuousPlayer;
      _pendingContinuousPlayer = null;
      final int index = pending ?? leagueEventProvider.activePlayerIndex;
      leagueEventProvider.activePlayerIndex = index.clamp(
        0,
        playersInMyGroup.length - 1,
      );
      return;
    }
    for (int i = 0; i < playersInMyGroup.length; i++) {
      LeaguePlayer player = playersInMyGroup[i];
      final List<int> seq = _isBracketNonCornhole
          ? _matchPuttsPerSequence(player)
          : (() {
              if (player.rounds == null || regRound >= player.rounds!.length) {
                return List<int>.filled(
                  leagueEventProvider.requiredPuttsPerStation.length,
                  0,
                );
              }
              final List<dynamic>? pps =
                  player.rounds![regRound].puttsPerSequence;
              if (pps == null) {
                return List<int>.filled(
                  leagueEventProvider.requiredPuttsPerStation.length,
                  0,
                );
              }
              return _ensureLen(
                List<int>.from(pps),
                leagueEventProvider.requiredPuttsPerStation.length,
              );
            })();
      final int putts = (pageIndex >= 0 && pageIndex < seq.length)
          ? seq[pageIndex]
          : 0;
      if (putts == 0 && !_doneBefore(player, pageIndex)) {
        leagueEventProvider.activePlayerIndex = i;
        return;
      } else {
        leagueEventProvider.activePlayerIndex = 0;
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _indicatorController = ScrollController();
    leagueEventProvider = Provider.of<LeagueEventProvider>(
      context,
      listen: false,
    );
    _openedAsAdmin = leagueEventProvider.adminRegisterScoreView;
    isFlex = leagueEventProvider.eventType == EventType.flex;
    // If not admin and isFlex is true, update regRound.
    if (!leagueEventProvider.adminRegisterScoreView && isFlex) {
      // Guard currentPlayerRound for safety
      regRound = leagueEventProvider.currentPlayerRound > 0
          ? leagueEventProvider.currentPlayerRound - 1
          : 0;
    } else {
      regRound = leagueEventProvider.regRound;
    }
    if (regRound < 0) regRound = 0;
    // Stations can change between rounds: read the entered round's format.
    leagueEventProvider.setRegisterRound(regRound);
    _ensureTeamAssignedOrExit();
    isStations = leagueEventProvider.eventFormat == EventFormat.stations;
    // Read dynamic stations from typed FormatConfig (fallback to defaults)
    final FormatConfig? cfg = leagueEventProvider.roundFormat;
    stationLabels = <String>[];
    stationKeys = <String>[]; // initialize the keys list
    if (cfg != null && cfg.stations.isNotEmpty) {
      stationDistanceIdx = <int>[];
      for (var i = 0; i < cfg.stations.length; i++) {
        final s = cfg.stations[i];
        // For Stations format: label is labelOverride only; never fall back to key or S{i+1}
        if (isStations) {
          final lbl =
              (s.labelOverride != null && s.labelOverride!.trim().isNotEmpty)
              ? s.labelOverride!.trim()
              : '';
          stationLabels.add(lbl);
          final keyTxt = (s.key.isNotEmpty) ? s.key : 'S${i + 1}';
          stationKeys.add(keyTxt);
        }
        // Keep indices (0 for custom) to align with legacy labeling arrays
        stationDistanceIdx.add(s.distanceIndex ?? 0);
      }
    } else {
      // Fallback: 6 stations, 6 putts each, distance indices 1..6
      stationDistanceIdx = List<int>.generate(6, (i) => i + 1);
      if (isStations) {
        // No config but Stations selected: keep labels empty; keys S1..S6
        stationLabels = List<String>.generate(6, (i) => '');
        stationKeys = List<String>.generate(6, (i) => 'S${i + 1}');
      }
    }
    // Ensure stationKeys is always initialized
    stationKeys = stationKeys.isNotEmpty ? stationKeys : <String>[];
    _baseStationLabels = List<String>.from(stationLabels);
    _baseStationKeys = List<String>.from(stationKeys);
    _baseStationDistanceIdx = List<int>.from(stationDistanceIdx);
    pageController = PageController(initialPage: 0);
    setInitialPageIndex();
    setInitialPlayerIndex();
  }

  @override
  void didChangeDependencies() {
    _ensureTeamAssignedOrExit();
    SettingsProvider settings = Provider.of<SettingsProvider>(
      context,
      listen: false,
    );
    if (settings.units == 'Meter') {
      dst = List<String>.from(settings.meterDstFull, growable: false);
    } else {
      dst = List<String>.from(settings.feetDstFull, growable: false);
    }
    super.didChangeDependencies();
  }

  @override
  void dispose() {
    // However the screen was left (back arrow, swipe, system back, or the
    // pops after saving), switch admin mode off so the next open from the
    // TD tools starts clean.
    leagueEventProvider.closeAdminRegisterScoreView(notify: false);
    leagueEventProvider.setRegisterRound(null);
    _indicatorController.dispose();
    pageController.dispose();
    super.dispose();
  }

  String _labelForIndex(int idx, int stationPos) {
    if (isStations) {
      if (_baseStationLabels.isEmpty) return '';
      // Gauntlet and Score by makes: the station differs per player.
      if (leagueEventProvider.ownStationRound &&
          !_isTieBreakPageIndex(stationPos)) {
        return '';
      }
      if (_isTieBreakPageIndex(stationPos)) {
        stationPos = _baseStationLabels.length - 1;
      } else if (_repeats) {
        stationPos = stationPos % _baseStationLabels.length;
      }
      final int effectiveIndex =
          stationPos >= 0 && stationPos < _baseStationLabels.length
          ? stationPos
          : _baseStationLabels.length - 1;
      if (effectiveIndex >= 0 && effectiveIndex < _baseStationLabels.length) {
        final lbl = _baseStationLabels[effectiveIndex];
        return lbl.trim(); // may be empty - that’s fine
      }
      return '';
    }
    if (idx >= 0 && idx < dst.length && dst[idx].isNotEmpty) {
      return dst[idx];
    }
    // No fallback to auto label
    return '';
  }

  int _wrapIndex(int i) {
    final len = _visibleStationCount();
    if (len == 0) return 0;
    final r = i % len;
    return r < 0 ? r + len : r;
  }

  int _prevPage(int p) {
    final int len = _visibleStationCount();
    if (len == 0) return 0;
    if (_tieBreakLocked) {
      final int minPage = _tieBreakLockMinPage();
      return p <= minPage ? minPage : p - 1;
    }
    return _wrapIndex(p - 1);
  }

  int _nextPage(int p) {
    final int len = _visibleStationCount();
    if (len == 0) return 0;
    return p + 1 >= len ? len - 1 : p + 1;
  }

  void _scheduleIndicatorAlignment(int index, {bool jump = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollIndicatorTo(index, jump: jump);
    });
  }

  void _scrollIndicatorTo(int index, {bool jump = false}) {
    if (!_indicatorController.hasClients) return;
    final controller = _indicatorController;
    final position = controller.position;
    final double viewport = position.viewportDimension;
    if (viewport <= 0) return;

    const double itemExtent = _indicatorItemExtent;
    final double targetStart = index * itemExtent;
    final double targetEnd = targetStart + itemExtent;

    final double currentStart = controller.offset;
    final double currentEnd = currentStart + viewport;

    double? newOffset;
    if (targetStart < currentStart) {
      newOffset = targetStart - itemExtent;
    } else if (targetEnd > currentEnd) {
      newOffset = targetEnd - viewport + itemExtent;
    }

    if (newOffset == null) return;

    final double clamped = newOffset.clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );

    if ((clamped - controller.offset).abs() < 1) return;

    if (jump) {
      controller.jumpTo(clamped);
    } else {
      controller.animateTo(
        clamped,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<LeagueEventProvider>(
      builder: (context, value, _) {
        final currentPlayer = _findCurrentPlayer(value);
        final currentGroup =
            value.adminRegisterScoreView ||
                !(value.activeEvent?.allowsGrouping ?? false)
            ? null
            : _getGroupForCurrentRound(currentPlayer);
        String groupName = currentGroup == null ? '' : currentGroup.toString();
        if (leagueEventProvider.adminRegisterScoreView &&
            _isBracketNonCornhole) {
          playersInMyGroup = _playersForAdminBracketMatch();
          myGroup = 1;
        } else if (leagueEventProvider.adminRegisterScoreView) {
          final groups = _availableGroups();
          final int preferredGroup = value.adminRegisterScoreGroup;
          if (preferredGroup > 0 && groups.contains(preferredGroup)) {
            _selectedGroup = preferredGroup;
          } else if (!groups.contains(_selectedGroup) &&
              _selectedGroup != _adminAllGroup) {
            _selectedGroup = _adminAllGroup;
          }
          myGroup = _selectedGroup == _adminAllGroup ? 1 : _selectedGroup;
          // Only include players in the selected group (or all)
          playersInMyGroup = leagueEventProvider.checkedInPlayers.where((
            player,
          ) {
            if (_selectedGroup == _adminAllGroup) {
              return _adminCanScorePlayer(player);
            }
            final rounds = player.rounds;
            if (rounds == null || regRound >= rounds.length) return false;
            return rounds[regRound].group == _selectedGroup;
          }).toList();
        } else if (_isBracketNonCornhole) {
          playersInMyGroup = _playersForCurrentBracketMatch();
        } else if (!(value.activeEvent?.allowsGrouping ?? false)) {
          // No grouping: include current player (and teammate for doubles non-cornhole)
          final String? selfUid = leagueEventProvider.uid;
          final bool includeMate =
              leagueEventProvider.isDoubles &&
              leagueEventProvider.eventFormat != EventFormat.cornhole;
          final String? mateUid = includeMate
              ? leagueEventProvider.pairMateForUid(selfUid)?.uid
              : null;
          playersInMyGroup = leagueEventProvider.checkedInPlayers.where((
            player,
          ) {
            if (player.uid == selfUid) return true;
            if (includeMate && mateUid != null && player.uid == mateUid) {
              return true;
            }
            return false;
          }).toList();
        } else {
          // Include all players in the same group
          if (currentGroup == null) {
            myGroup = 1;
            playersInMyGroup = [];
          } else {
            myGroup = currentGroup;
            playersInMyGroup = leagueEventProvider.checkedInPlayers
                .where(
                  (player) =>
                      player.rounds != null &&
                      regRound < player.rounds!.length &&
                      player.rounds![regRound].group == myGroup,
                )
                .toList();
          }
        }
        playersInMyGroup = _groupDoublesPlayers(playersInMyGroup);
        _leaveIfConfirmed();

        final FormatConfig? roundFormat = isStations ? value.roundFormat : null;
        final FormatConfig? infoFormat =
            roundFormat == null || roundFormat.stations.isEmpty
            ? null
            : roundFormat;

        return Scaffold(
          appBar: AppBar(
            toolbarHeight: 40,
            // The info button takes its room from here, not from the title.
            leadingWidth: infoFormat != null ? 56 : 100,
            leading: IconButton(
              icon: Icon(
                Icons.adaptive.arrow_back,
                color: context.appColors.textPrimary,
              ),
              onPressed: () {
                value.closeAdminRegisterScoreView();
                Navigator.pop(context);
              },
            ),
            title: value.adminRegisterScoreView
                ? FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.chevron_left),
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints.tightFor(
                            width: 36,
                            height: 36,
                          ),
                          onPressed: _isBracketNonCornhole
                              ? null
                              : () {
                                  setState(() {
                                    _selectedGroup = _prevGroup(_selectedGroup);
                                    setInitialPageIndex();
                                    setInitialPlayerIndex();
                                  });
                                },
                        ),
                        const HorizontalGap.tiny(),
                        Builder(
                          builder: (context) {
                            if (_isBracketNonCornhole) {
                              return AppText.body(
                                _bracketRoundTitle(),
                                fontWeight: FontWeight.bold,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              );
                            }
                            final groups = _availableGroups();
                            final String label =
                                _selectedGroup == _adminAllGroup
                                ? 'Round ${regRound + 1} | All'
                                : 'Round ${regRound + 1} | Group $_selectedGroup';
                            return AppText.body(
                              groups.isEmpty
                                  ? 'Round ${regRound + 1} | All'
                                  : label,
                              fontWeight: FontWeight.bold,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            );
                          },
                        ),
                        const HorizontalGap.tiny(),
                        IconButton(
                          icon: const Icon(Icons.chevron_right),
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints.tightFor(
                            width: 36,
                            height: 36,
                          ),
                          onPressed: _isBracketNonCornhole
                              ? null
                              : () {
                                  setState(() {
                                    _selectedGroup = _nextGroup(_selectedGroup);
                                    setInitialPageIndex();
                                    setInitialPlayerIndex();
                                  });
                                },
                        ),
                      ],
                    ),
                  )
                : AppText.body(
                    _isBracketNonCornhole
                        ? _bracketRoundTitle()
                        : !(value.activeEvent?.allowsGrouping ?? false)
                        ? (value.eventType == EventType.flex
                              ? 'Round ${regRound + 1} | Flex'
                              : 'Round ${regRound + 1}')
                        : 'Round ${regRound + 1} | Group $groupName',
                    fontWeight: FontWeight.bold,
                  ),
            centerTitle: true,

            // Include Save button in the app bar, if all putts are entered.
            actions: [
              _buildSaveButton(value),
              if (infoFormat != null)
                StationInfoButton(
                  format: infoFormat,
                  stations: _infoStations(infoFormat),
                  sequence: pageIndex,
                  standardDistances: dst,
                  tieBreak: _isTieBreakPageIndex(pageIndex),
                ),
            ],
          ),
          body: Column(
            children: [
              const OfflineBanner(),
              GestureDetector(
                onPanUpdate: ((details) {
                  // Swiping in right direction.
                  if (details.delta.dx > 0) {
                    final int prev = _prevPage(pageIndex);
                    if (prev != pageIndex) {
                      pageController.animateToPage(
                        prev,
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.decelerate,
                      );
                    }
                  }

                  // Swiping in left direction.
                  if (details.delta.dx < 0) {
                    final int next = _nextPage(pageIndex);
                    if (next != pageIndex) {
                      pageController.animateToPage(
                        next,
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.decelerate,
                      );
                    }
                  }
                }),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    buildDistanceIndicatorCircles(value),
                    buildDistanceHeaderAndArrows(),
                  ],
                ),
              ),
              Expanded(
                child: RegisterScoreScores(
                  dst: dst,
                  pageIndex: pageIndex,
                  playersInMyGroup: playersInMyGroup,
                  value: value,
                  regRound: regRound,
                  pageController: pageController, // pass the controller here
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Stations header: the row holding the title and the previous and next
  /// links, and the room each link takes from the title.
  static const double _headerRowHeight = 48;
  static const double _headerLinkWidth = 104;

  Widget buildDistanceHeaderAndArrows() {
    final LeagueEventProvider provider = context.read<LeagueEventProvider>();
    if (stationDistanceIdx.isEmpty) {
      return Container(height: 68);
    }
    final bool showMeta = isStations;
    final double headerHeight = showMeta ? 120 : 68;
    return Container(
      constraints: BoxConstraints(
        minHeight: headerHeight,
        maxHeight: headerHeight,
      ),
      decoration: const BoxDecoration(
        //color: kPrimaryC,
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          PageView.builder(
            controller: pageController,
            onPageChanged: (newPageIndex) {
              updatePageIndex(newPageIndex);
            },
            itemCount: _visibleStationCount(),
            itemBuilder: (context, pIndex) {
              final idx = _distanceIndexAt(pIndex);
              final String keyTxt = isStations ? _stationKeyAt(pIndex) : '';
              final String labelTxt = _labelForIndex(idx, pIndex);
              final Widget title = AppText.heading2(
                isStations
                    ? (() {
                        final hasKey = keyTxt.isNotEmpty;
                        final hasLabel = labelTxt.trim().isNotEmpty;
                        if (hasKey && hasLabel) {
                          return '$keyTxt - ${labelTxt.trim()}';
                        }
                        if (hasKey) {
                          return keyTxt;
                        }
                        return labelTxt.trim();
                      })()
                    : labelTxt,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              );
              if (!showMeta) return Center(child: title);
              // Stations: the title shares the top row with the previous
              // and next links, and the station details get the full width
              // below them, so neither runs into the links.
              return Column(
                children: [
                  SizedBox(
                    height: _headerRowHeight,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: _headerLinkWidth,
                      ),
                      child: Center(child: title),
                    ),
                  ),
                  const VerticalGap.small(),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: _stationMetaLine(provider, pIndex),
                  ),
                ],
              );
            },
          ),
          Positioned(
            left: 0,
            top: showMeta ? 0 : null,
            height: showMeta ? _headerRowHeight : null,
            child: TextButton(
              onPressed: () {
                final prev = _prevPage(pageIndex);
                pageController.animateToPage(
                  prev,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.decelerate,
                );
              },
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Icon(
                    Icons.arrow_back_ios,
                    color: context.appColors.secondary,
                    size: 16,
                  ),
                  Text(
                    (isStations && stationKeys.isNotEmpty)
                        ? _stationKeyAt(_prevPage(pageIndex))
                        : _labelForIndex(
                            _distanceIndexAt(_prevPage(pageIndex)),
                            _prevPage(pageIndex),
                          ),
                    style: context.appText.body
                        .copyWith(fontWeight: FontWeight.bold)
                        .copyWith(color: context.appColors.secondary),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            right: 0,
            top: showMeta ? 0 : null,
            height: showMeta ? _headerRowHeight : null,
            child: TextButton(
              onPressed: () {
                if (_hasMissingScoresAt(pageIndex)) {
                  _confirmSkipWithMissingScores().then((proceed) {
                    if (!proceed) return;
                    final next = _nextPage(pageIndex);
                    pageController.animateToPage(
                      next,
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.decelerate,
                    );
                  });
                  return;
                }
                final next = _nextPage(pageIndex);
                pageController.animateToPage(
                  next,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.decelerate,
                );
              },
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    (isStations && stationKeys.isNotEmpty)
                        ? _stationKeyAt(_nextPage(pageIndex))
                        : _labelForIndex(
                            _distanceIndexAt(_nextPage(pageIndex)),
                            _nextPage(pageIndex),
                          ),
                    style: context.appText.body
                        .copyWith(fontWeight: FontWeight.bold)
                        .copyWith(color: context.appColors.secondary),
                  ),
                  const HorizontalGap.tiny(),
                  Icon(
                    Icons.arrow_forward_ios,
                    color: context.appColors.secondary,
                    size: 16,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Stations the info button is about: the one on screen, or in a
  /// Gauntlet or Score by makes the ones the group's players putt from on
  /// this page. Empty means every station. Tie-breaks are played on the
  /// last station.
  List<int> _infoStations(FormatConfig cfg) {
    final int last = cfg.stations.length - 1;
    if (_isTieBreakPageIndex(pageIndex)) return <int>[last];
    if (!cfg.perPlayerStation) {
      return <int>[
        min(leagueEventProvider.stationIndexForSequence(pageIndex), last),
      ];
    }
    final Set<int> at = <int>{};
    for (final LeaguePlayer player in playersInMyGroup) {
      final Round? round = _roundFor(player);
      if (round == null) continue;
      // Through the Gauntlet before this page: at no station.
      final int? done = leagueEventProvider.gauntletStateFor(round)?.finishedAt;
      if (done != null && done <= pageIndex) continue;
      at.add(min(leagueEventProvider.ownStationFor(round, pageIndex), last));
    }
    return at.toList()..sort();
  }

  Widget _stationMetaLine(LeagueEventProvider provider, int stationIndex) {
    final cfg = provider.roundFormat;
    if (cfg == null || cfg.stations.isEmpty) {
      return const SizedBox.shrink();
    }
    final int effectiveIndex = stationIndex < cfg.stations.length
        ? stationIndex
        : cfg.stations.length - 1;
    final station = cfg.stations[effectiveIndex];
    final int putts = station.putts;
    // Survival and Time count one point per hit, whatever the station says.
    final int weight = cfg.onePointPerHit ? 1 : station.weight;
    // Lose missed putts: each player putts with what they have left.
    final String puttsLabel = cfg.isLosePutts
        ? 'All putts left'
        : cfg.perPlayerStation
        // Each player putts their own station's putts.
        ? 'Each player at their own station'
        : '$putts putt${putts == 1 ? '' : 's'}';
    // By makes: each station has its own points, shown by the player.
    final String weightLabel = cfg.isByMakes
        ? ''
        : '$weight pt${weight == 1 ? '' : 's'} / hit';
    // The page's station isn't everyone's when each player has their own.
    final List<String> tagList = cfg.perPlayerStation
        ? const <String>[]
        : station.tags;
    final String tagsLabel = tagList.isNotEmpty ? tagList.join(' • ') : '';

    // Details, not a heading: muted and a step smaller than the title.
    return Column(
      children: [
        AppText.bodySmall(
          weightLabel.isNotEmpty ? '$puttsLabel · $weightLabel' : puttsLabel,
          color: context.appColors.textMuted,
          fontWeight: FontWeight.w600,
          textAlign: TextAlign.center,
          maxLines: 2,
        ),
        if (tagsLabel.isNotEmpty) ...[
          const VerticalGap.tiny(),
          AppText.bodySmall(
            tagsLabel,
            color: context.appColors.textMuted,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ],
    );
  }

  Container buildDistanceIndicatorCircles(LeagueEventProvider value) {
    return Container(
      color: context.appColors.background,
      alignment: Alignment.center,
      height: 20,
      width: double.infinity,
      child: ListView.builder(
        controller: _indicatorController,
        primary: false,
        scrollDirection: Axis.horizontal,
        itemCount: _visibleStationCount(),
        shrinkWrap: true,
        itemBuilder: (context, iIndex) {
          // Players already done (or out) in a target round don't play it.
          final List<LeaguePlayer> playing = [
            for (final player in playersInMyGroup)
              if (!_skipsStation(player, iIndex)) player,
          ];
          return InkWell(
            onTap: () {
              if (_tieBreakLocked && iIndex < _tieBreakLockMinPage()) {
                return;
              }
              setState(() {
                pageIndex = iIndex;
              });
              _scheduleIndicatorAlignment(iIndex);
              pageController.animateToPage(
                pageIndex,
                duration: const Duration(milliseconds: 300),
                curve: Curves.decelerate,
              );
            },
            child: Container(
              margin: EdgeInsets.only(
                left:
                    _isBracketNonCornhole &&
                        iIndex == _baseStationDistanceIdx.length
                    ? 16
                    : 4,
                right: 4,
              ),
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                // Updated color logic: avoid green if there is no data at all for this station
                color: (() {
                  if (playing.isEmpty) {
                    // Everyone was done before it in a target round.
                    return _isTargetRound
                        ? context.appColors.success
                        : context.gameColors.stormputt.withValues(alpha: 0.5);
                  }
                  final bool anyStarted = playing.any(
                    (p) => _pagePuttsForPlayer(p, iIndex) > 0,
                  );
                  // Players can need different putts (Survival misses add
                  // putts), so each is checked on their own.
                  final bool allComplete = playing.every(
                    (p) => _playerDoneAt(p, iIndex),
                  );
                  if (!anyStarted) {
                    return context.gameColors.stormputt.withValues(alpha: 0.5);
                  }
                  if (allComplete) {
                    return context.appColors.success;
                  }
                  return context.appColors.primary;
                })(),
                border: Border.all(
                  width: 3,
                  color: iIndex == pageIndex
                      ? context.appColors.textPrimary
                      : Colors.transparent,
                ),
                borderRadius: BorderRadius.circular(50),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSaveButton(LeagueEventProvider value) {
    // Check if every player in the group has entered putts for all distances.
    final int visibleStationsCount = _visibleStationCount();
    bool showSaveButton = _isTargetRound
        ? playersInMyGroup.isNotEmpty &&
              playersInMyGroup.every((p) => _progressFor(p)?.complete ?? false)
        : _isBracketNonCornhole
        ? (_isBracketMatchDecidedNow() &&
              // A match rule checks every member itself.
              (!value.isDoubles ||
                  _matchRule != null ||
                  _allDisplayedPlayersCompleteRegulation()))
        : playersInMyGroup.isNotEmpty &&
              visibleStationsCount > 0 &&
              playersInMyGroup.every((player) {
                final List<int> seq = (() {
                  final rounds = player.rounds;
                  if (rounds == null || regRound >= rounds.length) {
                    return const <int>[];
                  }
                  final pps = rounds[regRound].puttsPerSequence;
                  if (pps == null) return const <int>[];
                  return _ensureLen(List<int>.from(pps), visibleStationsCount);
                })();
                if (seq.isEmpty) return false;
                for (int s = 0; s < visibleStationsCount; s++) {
                  final int required = _requiredPuttsAt(s);
                  final int val = (s < seq.length) ? seq[s] : 0;
                  if (val != required || required <= 0) {
                    return false; // must exactly meet required putts
                  }
                }
                return true;
              });
    // Always the round on screen. The current round can move on while this
    // screen is open, and confirming that one would save it as DNS.
    final int roundIndex = regRound;
    final bool allowAdminConfirmForPuttFormats =
        value.adminRegisterScoreView &&
        (value.eventFormat == EventFormat.stormputt ||
            value.eventFormat == EventFormat.stations);

    return Visibility(
      visible:
          showSaveButton &&
          !_groupRoundSaved &&
          (!value.adminRegisterScoreView || allowAdminConfirmForPuttFormats),
      maintainSize: true,
      maintainAnimation: true,
      maintainState: true,
      child: Padding(
        padding: const EdgeInsets.only(right: 14.0, top: 2.0),
        child: SizedBox(
          height: 36,
          child: ElevatedButton(
            onPressed: () {
              //Press Save group round
              showDefaultDialog(
                context: context,
                title: 'Confirm and Save',
                content: const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Confirm scores are correct and ready to be saved?\nThis can\'t be undone.',
                    ),
                  ],
                ),
                actions: [
                  // Cancel button
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      'Cancel',
                      style: context.appText.body
                          .copyWith(fontWeight: FontWeight.bold)
                          .copyWith(color: context.appColors.error),
                    ),
                  ),
                  // Confirm and save button
                  TextButton(
                    onPressed: () async {
                      Navigator.of(context).pop();
                      // Someone else got there first: the screen is closing.
                      if (_groupRoundSaved) return;
                      _confirming = true;
                      showDialog(
                        context: context,
                        barrierDismissible: false,
                        builder: (BuildContext dialogContext) {
                          return Dialog(
                            child: Padding(
                              padding: const EdgeInsets.all(8.0),
                              child: Consumer<LeagueEventProvider>(
                                builder: (consumerContext, value, _) {
                                  return Column(
                                    mainAxisSize: MainAxisSize.min,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      CupertinoActivityIndicator(
                                        color:
                                            consumerContext.appColors.success,
                                        radius: 36,
                                      ),
                                      const VerticalGap.small(),
                                      AppText.body(
                                        'Saving Round $roundIndex',
                                        textAlign: TextAlign.center,
                                        fontWeight: FontWeight.bold,
                                      ),
                                      AppText.bodySmall(
                                        'Keep this window open until complete.',
                                        textAlign: TextAlign.center,
                                      ),
                                      TweenAnimationBuilder(
                                        tween: Tween<double>(
                                          begin: 0,
                                          end: value.saveProgress,
                                        ),
                                        duration: const Duration(
                                          milliseconds: 400,
                                        ),
                                        builder:
                                            (
                                              BuildContext animContext,
                                              double progressValue,
                                              Widget? child,
                                            ) {
                                              return AppText.heading2(
                                                '${progressValue.toInt()}%',
                                              );
                                            },
                                      ),
                                    ],
                                  );
                                },
                              ),
                            ),
                          );
                        },
                      );

                      final RoundSaveResult result = await value
                          .finishAndSaveRoundsForPlayers(
                            playersInMyGroup,
                            context,
                            roundIndex,
                          );

                      if (!mounted) return;
                      Navigator.of(context).pop();
                      if (result.notSaved.isNotEmpty) {
                        // Stay here so the group can confirm again.
                        setState(() {
                          _confirming = false;
                          _mustConfirmAgain = true;
                        });
                        showErrorSnackbar(
                          'Not all scores were saved',
                          'Check your connection and confirm again. '
                              'Missing: ${result.notSaved.join(', ')}',
                          context,
                        );
                        return;
                      }
                      Navigator.of(context).pop();
                    },
                    style: TextButton.styleFrom(
                      backgroundColor: context.appColors.success,
                    ),
                    child: AppText.body(
                      'Confirm and Save',
                      fontWeight: FontWeight.bold,
                      color: context.appColors.onSecondary,
                    ),
                  ),
                ],
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: context.appColors.primary,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              minimumSize: const Size(0, 32),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              "Confirm",
              style: TextStyle(
                color: context.appColors.onPrimary,
                fontSize: 16,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
