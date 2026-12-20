import 'package:dgputt/components/default_dialog.dart';
import 'package:dgputt/screens/league/views/event/shared/td_tools/td_event_summary.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/round_time_label.dart';
import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/cornhole_models.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/services/league/bracket_view_service.dart';
import 'package:dgputt/screens/league/views/event/cornhole/cornhole_register_score.dart';
import 'package:dgputt/screens/league/views/event/shared/td_tools/td_setup_summary.dart';
import 'package:dgputt/screens/league/views/event/shared/td_tools/td_tools_event_actions.dart';
import 'package:dgputt/screens/league/views/event/views/bracket/bracket_setup_checklist.dart';
import 'package:dgputt/screens/league/views/event/views/bracket/bracket_view.dart';
import 'package:dgputt/screens/league/views/event/views/register_score/register_score_view.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';

class BracketTdToolsPageView extends StatelessWidget {
  const BracketTdToolsPageView({super.key});

  Widget _playPauseButton(
    BuildContext context,
    LeagueEventProvider value, {
    required int roundCount,
  }) {
    final bool ongoing = value.ongoing;
    final bool eventStarted = value.started;
    final int targetRound = value.currentRound > 0 ? value.currentRound : 1;
    return AppButton.primary(
      icon: ongoing ? Icons.pause : Icons.play_arrow,
      label: ongoing ? 'Pause' : (eventStarted ? 'Resume' : 'Start'),
      size: AppButtonSize.compact,
      disabled: !ongoing && !eventStarted && roundCount <= 0,
      onPressed: () {
        if (ongoing) {
          showDefaultDialog(
            context: context,
            title: 'Pause event?',
            content: const Text('This will pause the event for all players.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () async {
                  Navigator.of(context).pop();
                  await value.changeCurrentRoundState(0);
                },
                child: const Text('Pause'),
              ),
            ],
          );
          return;
        }
        value.changeCurrentRoundState(targetRound);
      },
    );
  }

  Widget _nextRoundButton(
    LeagueEventProvider value, {
    required int roundCount,
  }) {
    final int currentRound = value.currentRound;
    final int currentRoundIndex = currentRound > 0 ? currentRound - 1 : 0;
    final bool canAdvance =
        currentRound > 0 &&
        currentRoundIndex < roundCount &&
        value.roundFinished(currentRoundIndex) &&
        currentRound < roundCount;
    return AppButton.primary(
      icon: Icons.skip_next,
      label: 'Start next round',
      size: AppButtonSize.compact,
      disabled: !canAdvance,
      onPressed: () async {
        if (!canAdvance) return;
        await value.changeCurrentRoundState(currentRound + 1);
      },
    );
  }

  String? _extractSideUid(Map<String, dynamic> match, String side) {
    // Preferred bracket keys
    final String directKey = side == 'A' ? 'playerAId' : 'playerBId';
    final dynamic direct = match[directKey];
    if (direct != null && direct.toString().trim().isNotEmpty) {
      return direct.toString().trim();
    }

    // Fallback keys used by some persisted variants
    final String altKey = side == 'A' ? 'player1Id' : 'player2Id';
    final dynamic alt = match[altKey];
    if (alt != null && alt.toString().trim().isNotEmpty) {
      return alt.toString().trim();
    }

    // Nested side object fallback
    final String nestedKey = side == 'A' ? 'player1' : 'player2';
    final dynamic nested = match[nestedKey];
    if (nested is Map) {
      final dynamic uid = nested['uid'];
      if (uid != null && uid.toString().trim().isNotEmpty) {
        return uid.toString().trim();
      }
    }

    return null;
  }

  String _nameForUid(LeagueEventProvider value, String? uid) {
    if (uid == null || uid.trim().isEmpty) return '';
    final String trimmedUid = uid.trim();
    if (trimmedUid.toUpperCase() == 'BYE') return 'BYE';
    for (final p in value.players) {
      if (p.uid == trimmedUid) return p.displayName ?? trimmedUid;
    }
    return trimmedUid;
  }

  String _displayNameForSide(
    LeagueEventProvider value,
    Map<String, dynamic> match,
    String side,
  ) {
    final String? uid = _extractSideUid(match, side);
    final String fromUid = _nameForUid(value, uid);
    if (fromUid.isNotEmpty) return fromUid;

    final String slotKey = side == 'A' ? 'playerASlot' : 'playerBSlot';
    final String slot = match[slotKey]?.toString().trim() ?? '';
    if (slot.isNotEmpty) return slot;

    final String sourceKey = side == 'A' ? 'sourceA' : 'sourceB';
    final String source = match[sourceKey]?.toString().trim() ?? '';
    if (source.isNotEmpty) return 'Winner $source';

    return 'TBD';
  }

  CornholeMatch? _existingMatchById(
    LeagueEventProvider value,
    int roundIndex,
    String matchId,
    String shortId,
  ) {
    if (matchId.isEmpty && shortId.isEmpty) return null;
    final List<CornholeMatch> roundMatches =
        value.matchesPerRound[roundIndex] ?? const <CornholeMatch>[];
    for (final m in roundMatches) {
      final String id = m.id?.toString().trim() ?? '';
      final String sid = m.shortId?.toString().trim() ?? '';
      if (matchId.isNotEmpty && id == matchId) return m;
      if (shortId.isNotEmpty && sid == shortId) return m;
    }
    return null;
  }

  CornholeMatch _toCornholeMatch(
    LeagueEventProvider value,
    int roundIndex,
    Map<String, dynamic> match,
  ) {
    final String matchId = match['matchId']?.toString() ?? '';
    final String shortId =
        match['humanShortId']?.toString() ?? match['code']?.toString() ?? '';
    final CornholeMatch? existing = _existingMatchById(
      value,
      roundIndex,
      matchId,
      shortId,
    );
    if (existing != null) {
      final String aName = _displayNameForSide(value, match, 'A');
      final String bName = _displayNameForSide(value, match, 'B');
      final Map<String, dynamic> player1 = Map<String, dynamic>.from(
        existing.player1,
      );
      final Map<String, dynamic> player2 = Map<String, dynamic>.from(
        existing.player2,
      );
      final String p1Name = player1['displayName']?.toString().trim() ?? '';
      final String p2Name = player2['displayName']?.toString().trim() ?? '';
      if (p1Name.isEmpty) {
        player1['displayName'] = aName;
      }
      if (p2Name.isEmpty) {
        player2['displayName'] = bName;
      }
      return CornholeMatch(
        id: existing.id,
        shortId: shortId.isNotEmpty ? shortId : existing.shortId,
        player1: player1,
        player2: player2,
        finished: existing.finished,
        started: existing.started,
        number: existing.number,
        suddenDeath: existing.suddenDeath,
        startingMemberOffset: existing.startingMemberOffset,
      );
    }

    final String? aId = _extractSideUid(match, 'A');
    final String? bId = _extractSideUid(match, 'B');
    final String aUid = aId?.trim() ?? '';
    final String bUid = bId?.trim() ?? '';
    final String aName = _displayNameForSide(value, match, 'A');
    final String bName = _displayNameForSide(value, match, 'B');
    return CornholeMatch(
      id: matchId.isNotEmpty ? matchId : null,
      shortId: shortId.isNotEmpty ? shortId : null,
      player1: <String, dynamic>{
        'uid': aUid,
        'displayName': aName,
        'sequences': <int>[],
        'score': 0,
        'winner': match['winnerId']?.toString() == aUid,
        'members': <Map<String, dynamic>>[
          <String, dynamic>{
            'uid': aUid,
            'displayName': aName,
            'sequences': <int>[],
          },
        ],
      },
      player2: <String, dynamic>{
        'uid': bUid,
        'displayName': bName,
        'sequences': <int>[],
        'score': 0,
        'winner': match['winnerId']?.toString() == bUid,
        'members': <Map<String, dynamic>>[
          <String, dynamic>{
            'uid': bUid,
            'displayName': bName,
            'sequences': <int>[],
          },
        ],
      },
      finished:
          (match['status']?.toString() == 'done') ||
          (match['status']?.toString() == 'walkover') ||
          (match['status']?.toString() == 'bye'),
      started: true,
      number: null,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Consumer<LeagueEventProvider>(
        builder: (context, value, _) {
          if (value.eventRef == null) {
            return const SizedBox.shrink();
          }
          if (value.finished) {
            return SingleChildScrollView(
              padding: context.appDimensions.paddingPage,
              child: Column(
                children: [
                  AppText.heading2(
                    '${value.activeEvent!.title} is finished',
                    textAlign: TextAlign.center,
                  ),
                  const VerticalGap.medium(),
                  TdEventSummary(value: value),
                  const VerticalGap.medium(),
                  TdToolsEventAction(
                    onTap: () {
                      value.changeEventFinishedState(EventState.ongoing);
                    },
                    icon: Icons.lock_open,
                    label: 'Reopen Event',
                  ),
                ],
              ),
            );
          }
          return StreamBuilder(
            stream: value.eventRef!.child('matches').onValue,
            builder: (context, snapshot) {
              final DatabaseEvent? dbEvent = snapshot.hasData
                  ? snapshot.data as DatabaseEvent
                  : null;
              final dynamic raw = dbEvent?.snapshot.value;
              final List<Map<String, dynamic>> rounds =
                  BracketViewService.parseRounds(raw);
              final List<Map<String, dynamic>> displayRounds = rounds.reversed
                  .toList();

              // Until the bracket is underway, the page is a checklist:
              // check in, teams, draw, start.
              if (!value.started && !value.bracketScoresEntered) {
                // Wait for the first snapshot, or a drawn bracket would
                // flash as not drawn yet.
                if (!snapshot.hasData) return const SizedBox.shrink();
                return Padding(
                  padding: EdgeInsets.only(
                    left: context.appDimensions.paddingPage.left,
                    right: context.appDimensions.paddingPage.right,
                    bottom: 8,
                  ),
                  child: BracketSetupChecklist(
                    value: value,
                    rounds: rounds,
                    sideName: (match, side) =>
                        _displayNameForSide(value, match, side),
                  ),
                );
              }

              if (rounds.isEmpty) {
                return const BracketView(showAdminTools: true);
              }

              final bool isCornholeBracket =
                  value.eventFormat == EventFormat.cornhole;

              return DefaultTabController(
                key: ValueKey<String>('${rounds.length}-${value.currentRound}'),
                length: rounds.length,
                initialIndex: (() {
                  final int idx = value.currentRound - 1;
                  if (idx < 0) return 0;
                  final int clamped = idx >= rounds.length
                      ? rounds.length - 1
                      : idx;
                  return (rounds.length - 1) - clamped;
                })(),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _playPauseButton(
                          context,
                          value,
                          roundCount: rounds.length,
                        ),
                        const HorizontalGap.small(),
                        _nextRoundButton(value, roundCount: rounds.length),
                      ],
                    ),
                    const VerticalGap.tiny(),
                    TabBar(
                      isScrollable: true,
                      tabs: [
                        for (final round in displayRounds)
                          Tab(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(round['shortName']?.toString() ?? 'Round'),
                                const HorizontalGap.small(),
                                RoundTimeLabel(
                                  value: value,
                                  index: (round['index'] as num?)?.toInt() ?? 0,
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const VerticalGap.tiny(),
                    Expanded(
                      child: TabBarView(
                        children: [
                          for (final round in displayRounds)
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (value.eventFormat == EventFormat.stations)
                                  Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: context
                                          .appDimensions
                                          .paddingPage
                                          .left,
                                    ),
                                    child: TdSetupSummary(
                                      items: [
                                        TdSetupItem.format(
                                          context,
                                          value,
                                          (round['index'] as num?)?.toInt() ??
                                              0,
                                        ),
                                      ],
                                    ),
                                  ),
                                Expanded(
                                  child: _TdStagePane(
                                    value: value,
                                    stageIndex:
                                        (round['index'] as num?)?.toInt() ?? 0,
                                    round: round,
                                    isCornholeBracket: isCornholeBracket,
                                    toMatch: _toCornholeMatch,
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _TdStagePane extends StatelessWidget {
  const _TdStagePane({
    required this.value,
    required this.stageIndex,
    required this.round,
    required this.isCornholeBracket,
    required this.toMatch,
  });

  final LeagueEventProvider value;
  final int stageIndex;
  final Map<String, dynamic> round;
  final bool isCornholeBracket;
  final CornholeMatch Function(LeagueEventProvider, int, Map<String, dynamic>)
  toMatch;

  int? _groupForMatch(
    LeagueEventProvider value,
    int roundIndex,
    Map<String, dynamic> match,
  ) {
    final String targetMatchId = match['matchId']?.toString() ?? '';
    final String targetShortId = match['humanShortId']?.toString() ?? '';
    final List<dynamic> roundMatches =
        round['matches'] as List<dynamic>? ?? const <dynamic>[];
    for (int i = 0; i < roundMatches.length; i++) {
      final dynamic raw = roundMatches[i];
      if (raw is! Map) continue;
      final String candidateMatchId = raw['matchId']?.toString() ?? '';
      final String candidateShortId = raw['humanShortId']?.toString() ?? '';
      if (targetMatchId.isNotEmpty && candidateMatchId == targetMatchId) {
        return i + 1;
      }
      if (targetShortId.isNotEmpty && candidateShortId == targetShortId) {
        return i + 1;
      }
    }

    int? groupForUid(String? uid) {
      if (uid == null || uid.isEmpty || uid == 'BYE') return null;
      for (final player in value.checkedInPlayers) {
        if (player.uid != uid && player.pairId != uid) continue;
        final rounds = player.rounds;
        if (rounds == null || roundIndex >= rounds.length) return null;
        final int group = rounds[roundIndex].group ?? 0;
        if (group > 0) return group;
      }
      return null;
    }

    return groupForUid(match['playerAId']?.toString()) ??
        groupForUid(match['playerBId']?.toString()) ??
        groupForUid((match['player1'] as Map?)?['uid']?.toString()) ??
        groupForUid((match['player2'] as Map?)?['uid']?.toString());
  }

  @override
  Widget build(BuildContext context) {
    void openScoresEditorForGroup({
      required int roundIndex,
      required int group,
      required String matchId,
    }) {
      value.openAdminRegisterScoreForExactMatch(
        roundIndex: roundIndex,
        group: group,
        matchId: matchId,
      );
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const RegisterScoreView()),
      );
    }

    return Column(
      children: [
        Expanded(
          child: BracketView(
            showAdminTools: stageIndex == 0,
            showStageTabs: false,
            stageIndex: stageIndex,
            enableTdCornholeEdit: true,
            onEditCornholeMatch: (roundIndex, match) async {
              if (!isCornholeBracket) {
                final int? group = _groupForMatch(value, roundIndex, match);
                final String matchId = match['matchId']?.toString() ?? '';
                if (group == null) {
                  showErrorSnackbar(
                    'Edit scores unavailable',
                    'Match group not found.',
                    context,
                  );
                  return;
                }
                openScoresEditorForGroup(
                  roundIndex: roundIndex,
                  group: group,
                  matchId: matchId,
                );
                return;
              }

              final String matchStatus = match['status']?.toString() ?? '';
              final bool matchFinished =
                  matchStatus == 'done' || matchStatus == 'walkover';
              final NavigatorState navigator = Navigator.of(context);
              if (matchFinished) {
                final Color confirmBg = context.appColors.secondary;
                final Color confirmFg = context.appColors.onSecondary;
                final bool? confirmed = await showDialog<bool>(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: const Text('Match Already Saved'),
                    content: const Text(
                      'This match has already been saved. Editing the score will update the event standings, but may not update what is saved on the players\' profiles.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => navigator.pop(false),
                        child: const Text('Cancel'),
                      ),
                      TextButton(
                        style: TextButton.styleFrom(backgroundColor: confirmBg),
                        onPressed: () => navigator.pop(true),
                        child: AppText.bodySmall(
                          'Edit Scores',
                          fontWeight: FontWeight.bold,
                          color: confirmFg,
                        ),
                      ),
                    ],
                  ),
                );
                if (confirmed != true) return;
              }

              await navigator.push(
                MaterialPageRoute(
                  builder: (_) => CornholeRegisterScore(
                    match: toMatch(value, roundIndex, match),
                    roundIndex: roundIndex,
                    isAdminOverride: true,
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
