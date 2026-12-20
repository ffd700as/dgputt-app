import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/screens/league/views/event/shared/td_tools/td_event_summary.dart';
import 'package:dgputt/models/cornhole_models.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/screens/league/views/event/shared/td_tools/td_tools_event_actions.dart';
import 'package:dgputt/design_system/carousel_indicator.dart';
import 'package:dgputt/screens/league/views/event/cornhole/components/results/match_card.dart';
import 'package:dgputt/screens/league/views/event/cornhole/components/td_tools/cornhole_create_new_round.dart';
import 'package:dgputt/screens/league/views/event/cornhole/components/td_tools/cornhole_next_step_card.dart';
import 'package:dgputt/screens/league/views/event/cornhole/components/td_tools/cornhole_pairing_chooser.dart';
import 'package:dgputt/services/league/cornhole_round_guidance.dart';
import 'package:dgputt/screens/league/views/event/cornhole/cornhole_register_score.dart';
import 'package:dgputt/components/default_dialog.dart';
import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/components/loading_dialog.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/finish_event_flow.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/round_time_label.dart';
import 'package:dgputt/screens/league/views/event/shared/td_tools/td_setup_checklist.dart';
import 'package:dgputt/screens/league/views/event/shared/td_tools/td_setup_steps.dart';
import 'package:dgputt/screens/league/views/event/shared/td_tools/td_setup_summary.dart';

enum _PairingChoice { roundRobin, swiss }

class CornholeTdToolsPageView extends StatefulWidget {
  const CornholeTdToolsPageView({super.key});

  @override
  State<CornholeTdToolsPageView> createState() =>
      _CornholeTdToolsPageViewState();
}

class _CornholeTdToolsPageViewState extends State<CornholeTdToolsPageView> {
  late PageController pageController = PageController(initialPage: pageIndex);

  late LeagueEventProvider leagueEventProvider;
  late int pageIndex;
  _PairingChoice _choice = _PairingChoice.swiss; // default; may flip based on N

  // --- Utilities and state for pairing choice ---
  bool _choiceInitialized = false;
  final Set<int> _roundsLoading = <int>{};

  void _ensureChoiceInitialized(int playerCount) {
    if (_choiceInitialized) return;
    _choice = _recommendedForN(playerCount);
    _choiceInitialized = true;
  }

  _PairingChoice _currentChoiceForN(int playerCount) {
    if (_choiceInitialized) return _choice;
    return _recommendedForN(playerCount);
  }

  PairingMode _modeForChoice(_PairingChoice choice) {
    return choice == _PairingChoice.roundRobin
        ? PairingMode.roundRobin
        : PairingMode.swiss;
  }

  bool _isRoundLoading(int roundIndex) => _roundsLoading.contains(roundIndex);

  void _setRoundLoading(int roundIndex, bool value) {
    setState(() {
      if (value) {
        _roundsLoading.add(roundIndex);
      } else {
        _roundsLoading.remove(roundIndex);
      }
    });
  }

  int _teamCountFor(List<LeaguePlayer> players) {
    final Map<String, int> teamSizes = <String, int>{};
    for (final p in players) {
      final String? pid = p.pairId;
      if (pid != null && pid.isNotEmpty) {
        teamSizes[pid] = (teamSizes[pid] ?? 0) + 1;
      }
    }
    // Count active teams with at least one active member.
    return teamSizes.values.where((count) => count >= 1).length;
  }

  void updatePageIndex(dynamic newPageIndex) {
    setState(() {
      pageIndex = newPageIndex;
    });

    pageController.animateToPage(
      newPageIndex,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  @override
  void initState() {
    leagueEventProvider = Provider.of<LeagueEventProvider>(
      context,
      listen: false,
    );
    pageIndex = leagueEventProvider.rounds - 1;
    super.initState();
  }

  int _rrRounds(int n) => CornholeRoundGuidance.roundRobinRounds(n);
  int _swissMin(int n) => CornholeRoundGuidance.swissMin(n);
  int _swissMax(int n) => CornholeRoundGuidance.swissMax(n);

  _PairingChoice _recommendedForN(int n) =>
      CornholeRoundGuidance.recommendsRoundRobin(n)
      ? _PairingChoice.roundRobin
      : _PairingChoice.swiss;

  // --- UI builder helpers ---
  Widget _roundHeader({
    required int roundIndex,
    required int playerCount,
    required PairingMode mode,
    required int rrEpochStartRound,
    required int rrEpochSize,
    PairingMode? previewMode,
  }) {
    final PairingMode effectiveMode = previewMode ?? mode;
    final String modeLabel = switch (effectiveMode) {
      PairingMode.roundRobin => 'Round Robin',
      PairingMode.float => 'Floating teams',
      PairingMode.swiss => 'Swiss system',
    };
    // Where this round sits in the event, in words the TD can act on.
    final String progressLine;
    if (effectiveMode == PairingMode.float) {
      // Floating teams run as long as the TD keeps creating rounds.
      progressLine = 'Teams are redrawn every round';
    } else if (effectiveMode == PairingMode.roundRobin) {
      final int totalThisEpoch = rrEpochSize > 0
          ? rrEpochSize
          : _rrRounds(playerCount);
      final int playedInEpoch = (roundIndex - rrEpochStartRound + 1).clamp(
        0,
        totalThisEpoch,
      );
      final int left = totalThisEpoch - playedInEpoch;
      progressLine = left > 0
          ? 'Round $playedInEpoch of $totalThisEpoch · $left left in this '
                'Round Robin'
          : 'Round $playedInEpoch of $totalThisEpoch · last round of this '
                'Round Robin';
    } else {
      final int rec = CornholeRoundGuidance.swissRecommended(playerCount);
      progressLine =
          'Recommended $rec rounds (min ${_swissMin(playerCount)}, '
          'max ${_swissMax(playerCount)})';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AppText.heading2('Round ${roundIndex + 1}'),
                Consumer<LeagueEventProvider>(
                  builder: (context, value, _) =>
                      _deleteRoundButton(context, value, roundIndex),
                ),
                const HorizontalGap.small(),
                Consumer<LeagueEventProvider>(
                  builder: (context, value, _) =>
                      RoundTimeLabel(value: value, index: roundIndex),
                ),
              ],
            ),
            AppText.bodySmall(modeLabel, fontWeight: FontWeight.bold),
          ],
        ),
        AppText.label(progressLine, color: context.appColors.textMuted),
      ],
    );
  }

  /// Trash icon beside the last round's title, grey while scores block it.
  Widget _deleteRoundButton(
    BuildContext context,
    LeagueEventProvider value,
    int roundIndex,
  ) {
    if (value.rounds <= 1 || roundIndex != value.rounds - 1) {
      return const SizedBox.shrink();
    }
    final String? blocker = value.cornholeRoundDeleteBlocker(roundIndex);
    return IconButton(
      icon: Icon(
        Icons.delete,
        color: blocker == null
            ? context.appColors.error
            : context.appColors.textPrimary.withValues(alpha: 0.5),
        size: 20,
      ),
      onPressed: () {
        if (blocker != null) {
          showErrorSnackbar('Can\'t be deleted', blocker, context);
          return;
        }
        _confirmDeleteRound(context, value, roundIndex);
      },
    );
  }

  void _confirmDeleteRound(
    BuildContext context,
    LeagueEventProvider value,
    int roundIndex,
  ) {
    showDefaultDialog(
      context: context,
      title: 'Delete Round',
      content: Text(
        'Delete Round ${roundIndex + 1} and its matches? No scores have been '
        'entered in it.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            'Cancel',
            style: context.appText.body
                .copyWith(fontWeight: FontWeight.bold)
                .copyWith(color: context.appColors.secondary),
          ),
        ),
        TextButton(
          style: TextButton.styleFrom(backgroundColor: context.appColors.error),
          onPressed: () async {
            // The round's page goes away with it, so take the navigator first.
            final NavigatorState navigator = Navigator.of(context);
            navigator.pop();
            updatePageIndex(roundIndex > 0 ? roundIndex - 1 : 0);

            showLoadingDialog(
              context: context,
              title: 'Deleting Round',
              spinnerColor: context.appColors.error,
            );
            try {
              await value.deleteCornholeRound();
            } finally {
              navigator.pop();
            }
          },
          child: Text(
            'Delete',
            style: context.appText.body
                .copyWith(fontWeight: FontWeight.bold)
                .copyWith(color: context.appColors.surface),
          ),
        ),
      ],
    );
  }

  bool _isWalkover(CornholeMatch m) {
    final String? p1 = m.player1['uid'] as String?;
    final String? p2 = m.player2['uid'] as String?;
    return p1 == 'BYE' || p2 == 'BYE';
  }

  Widget _matchesList(List<CornholeMatch> matches, int roundIndex) {
    // Sort matches: ongoing, then not-started, then finished; within each group by match number, walkovers after played matches
    final sortedMatches = List<CornholeMatch>.from(matches)
      ..sort((a, b) {
        int statusRank(CornholeMatch match) {
          final bool finished = match.finished ?? false;
          if (finished) return 2;
          final bool started = match.started ?? false;
          return started ? 0 : 1;
        }

        final int aRank = statusRank(a);
        final int bRank = statusRank(b);
        if (aRank != bRank) {
          return aRank.compareTo(bRank);
        }

        final int? aNumber = a.number;
        final int? bNumber = b.number;
        if (aNumber != null || bNumber != null) {
          if (aNumber != null && bNumber != null && aNumber != bNumber) {
            return aNumber.compareTo(bNumber);
          }
          if (aNumber != null && bNumber == null) return -1;
          if (bNumber != null && aNumber == null) return 1;
        }

        final bool aWalk = _isWalkover(a);
        final bool bWalk = _isWalkover(b);
        if (aWalk != bWalk) return aWalk ? 1 : -1;

        return CornholeMatch.compareByNumberThenId(a, b);
      });
    return ListView.builder(
      itemCount: sortedMatches.length,
      itemBuilder: (context, i) {
        final m = sortedMatches[i];
        final bool isWalkover = _isWalkover(m);
        return MatchCard(
          match: m,
          onEdit: isWalkover
              ? null
              : () {
                  void navigateToEdit() {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => CornholeRegisterScore(
                          match: m,
                          roundIndex: roundIndex,
                          isAdminOverride: true,
                        ),
                      ),
                    );
                  }

                  if (m.finished == true) {
                    showDefaultDialog(
                      context: context,
                      title: 'Match Already Saved',
                      content: const Text(
                        'This match has already been saved. Editing the score will update the event standings, but may not update what is saved on the players\' profiles.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('Cancel'),
                        ),
                        TextButton(
                          style: TextButton.styleFrom(
                            backgroundColor: context.appColors.secondary,
                          ),
                          onPressed: () {
                            Navigator.of(context).pop();
                            navigateToEdit();
                          },
                          child: AppText.bodySmall(
                            'Edit Scores',
                            fontWeight: FontWeight.bold,
                            color: context.appColors.onSecondary,
                          ),
                        ),
                      ],
                    );
                  } else {
                    navigateToEdit();
                  }
                },
        );
      },
    );
  }

  Widget _playPauseButton({
    required BuildContext context,
    required bool ongoing,
    required bool eventStarted,
    required bool canStart,
    required LeagueEventProvider value,
    required int roundIndex,
  }) {
    return AppButton.primary(
      icon: ongoing ? Icons.pause : Icons.play_arrow,
      label: ongoing ? 'Pause' : (eventStarted ? 'Resume' : 'Start'),
      disabled: !ongoing && !eventStarted && !canStart,
      onPressed: () {
        if (!ongoing && !eventStarted && !canStart) return;
        if (ongoing) {
          showDefaultDialog(
            context: context,
            title: 'Pause round?',
            content: const Text('This will pause the event for all players.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  value.changeCurrentRoundState(0);
                },
                child: const Text('Pause'),
              ),
            ],
          );
        } else {
          value.changeCurrentRoundState(roundIndex + 1);
        }
      },
    );
  }

  /// Round 1 before it starts, as the shared setup checklist. Pairing is
  /// one step: the system is picked inside it and the main button both sets
  /// the system and draws the matches.
  Widget _roundOneChecklist({
    required LeagueEventProvider value,
    required List<CornholeMatch> matches,
    required int entrantCount,
    required bool isLoading,
  }) {
    const int roundIndex = 0;
    final bool floating = value.isFloatingTeams;
    final bool fixedDoubles = value.isDoubles && !floating;
    final bool drawn = matches.isNotEmpty;
    final int players = value.checkedInPlayers.length;
    final String matchCount =
        '${matches.length} ${matches.length == 1 ? 'match' : 'matches'}';

    // [mode] is null for a redo, which keeps the system already chosen.
    Future<void> pair({PairingMode? mode}) async {
      if (_isRoundLoading(roundIndex)) return;
      _setRoundLoading(roundIndex, true);
      try {
        if (mode != null) await value.setPairingMode(mode);
        await value.generateMatchesForRound(roundIndex);
      } finally {
        if (mounted) _setRoundLoading(roundIndex, false);
      }
    }

    final TdSetupStep pairStep;
    if (floating) {
      pairStep = TdSetupStep(
        title: 'Draw round 1',
        done: drawn,
        doneText: '$matchCount with new teams',
        currentText:
            'Teams and matches are drawn fresh every round, so there is no '
            'team setup.',
        waitText: 'Needs players checked in first',
        editLabel: 'Redraw',
        onEdit: () => pair(),
        inline: players.isOdd
            ? AppText.label(
                '$players players make ${players ~/ 2} teams of 2 and 1 '
                'player alone. Playing alone rotates between rounds.',
                color: context.appColors.textMuted,
              )
            : null,
        action: TdSetupAction(
          label: 'Draw round 1',
          icon: Icons.shuffle,
          isLoading: isLoading,
          onPressed: () => pair(mode: PairingMode.float),
        ),
      );
    } else {
      _ensureChoiceInitialized(entrantCount);
      final bool rrChosen = _choice == _PairingChoice.roundRobin;
      final bool rrRecommended = CornholeRoundGuidance.recommendsRoundRobin(
        entrantCount,
      );
      final String drawnMode = value.pairingMode == PairingMode.roundRobin
          ? 'Round Robin'
          : 'Swiss';
      pairStep = TdSetupStep(
        title: 'Pair round 1',
        done: drawn,
        doneText: '$drawnMode · $matchCount',
        currentText:
            'Pick how matches are paired. It is kept for the whole event.',
        waitText: fixedDoubles
            ? 'Needs teams first'
            : 'Needs players checked in first',
        editLabel: 'Redo',
        onEdit: () => pair(),
        inline: Column(
          children: [
            TdSetupOption(
              title: 'Swiss',
              subtitle:
                  '${CornholeRoundGuidance.swissRecommended(entrantCount)} '
                  'rounds recommended (${_swissMin(entrantCount)} to '
                  '${_swissMax(entrantCount)}). Similar records meet, and '
                  'late arrivals can join from the next round.',
              selected: !rrChosen,
              badge: rrRecommended ? null : 'Recommended',
              onTap: () => setState(() => _choice = _PairingChoice.swiss),
            ),
            TdSetupOption(
              title: 'Round Robin',
              subtitle:
                  '${_rrRounds(entrantCount)} rounds. Everyone plays everyone '
                  'once. Pick it only when the roster is final.',
              selected: rrChosen,
              badge: rrRecommended ? 'Recommended' : null,
              onTap: () => setState(() => _choice = _PairingChoice.roundRobin),
            ),
          ],
        ),
        action: TdSetupAction(
          label: rrChosen
              ? 'Pair round 1 with Round Robin'
              : 'Pair round 1 with Swiss',
          icon: rrChosen ? Icons.format_list_numbered_rounded : Icons.shuffle,
          isLoading: isLoading,
          onPressed: () => pair(mode: _modeForChoice(_choice)),
        ),
      );
    }

    return TdSetupChecklist(
      readySubtitle:
          'Matches are drawn. Redo them any time before the first score.',
      steps: [
        // Two entrants is the floor for a match: two players, two fixed
        // teams, or three floating players (a pair against one alone).
        TdSetupSteps.checkIn(
          context,
          value,
          minimum: floating
              ? 3
              : fixedDoubles
              ? 4
              : 2,
        ),
        if (fixedDoubles) TdSetupSteps.teams(context, value),
        pairStep,
        TdSetupSteps.start(
          value,
          waitText: floating
              ? 'Needs round 1 drawn first'
              : 'Needs round 1 matches first',
        ),
      ],
      below: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TdSetupSummary(
            items: [TdSetupItem.format(context, value, roundIndex)],
          ),
          if (drawn) ...[
            const VerticalGap.small(),
            TdSetupMatchList(
              title: 'Round 1 matches',
              matches: [
                for (final m in matches)
                  (_sideName(m.player1), _sideName(m.player2)),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// A side's name for the match list: its own name, else its members'.
  String _sideName(Map<String, dynamic> side) {
    if ((side['uid']?.toString() ?? '') == 'BYE') return 'Bye';
    final String name = side['displayName']?.toString().trim() ?? '';
    if (name.isNotEmpty) return name;
    final List<dynamic> members = side['members'] as List<dynamic>? ?? const [];
    final String joined = members
        .whereType<Map>()
        .map((m) => m['displayName']?.toString().trim() ?? '')
        .where((n) => n.isNotEmpty)
        .join(' & ');
    return joined.isEmpty ? 'TBD' : joined;
  }

  /// Redoing a draw replaces matches players may already be walking to, so
  /// it asks first.
  void _confirmRedo(
    BuildContext context, {
    required int roundIndex,
    required bool floating,
    required Future<void> Function() onConfirm,
  }) {
    showDefaultDialog(
      context: context,
      title: floating
          ? 'Redraw round ${roundIndex + 1}?'
          : 'Redo round ${roundIndex + 1} matches?',
      content: AppText.body(
        floating
            ? 'New teams and matches replace the current ones. Use this '
                  'for a late arrival or a mistake.'
            : 'New matches replace the current ones. Use this for a late '
                  'arrival or a mistake.',
        context: context,
      ),
      actions: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppButton.text(
              label: 'Cancel',
              onPressed: () => Navigator.of(context).pop(),
            ),
            AppButton.primary(
              label: floating ? 'Redraw' : 'Redo matches',
              onPressed: () {
                Navigator.of(context).pop();
                onConfirm();
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget _roundOneChooser({
    required int playerCount,
    required LeagueEventProvider value,
    required int roundIndex,
    required bool isLoading,
  }) {
    if (value.isFloatingTeams) {
      return _floatingRoundOneSetup(
        value: value,
        roundIndex: roundIndex,
        isLoading: isLoading,
      );
    }
    _ensureChoiceInitialized(playerCount);
    final String unitLabel = value.isDoubles
        ? (playerCount == 1 ? 'team' : 'teams')
        : (playerCount == 1 ? 'player' : 'players');
    final bool canSetup =
        playerCount >= 2 && (!value.isDoubles || value.allDoublesPaired);
    final String? blocker = playerCount < 2
        ? 'Need at least 2 checked-in $unitLabel to set up matches.'
        : (value.isDoubles && !value.allDoublesPaired)
        ? 'Put every player in a team first.'
        : null;

    return CornholePairingChooser(
      entrantCount: playerCount,
      unitLabel: unitLabel,
      roundRobinSelected: _choice == _PairingChoice.roundRobin,
      onSelectRoundRobin: (rr) => setState(
        () => _choice = rr ? _PairingChoice.roundRobin : _PairingChoice.swiss,
      ),
      canSetup: canSetup,
      setupBlocker: blocker,
      isLoading: isLoading,
      onSetup: () async {
        if (!canSetup || _isRoundLoading(roundIndex)) return;
        _setRoundLoading(roundIndex, true);
        try {
          await value.setPairingMode(
            _choice == _PairingChoice.roundRobin
                ? PairingMode.roundRobin
                : PairingMode.swiss,
          );
          await value.generateMatchesForRound(roundIndex);
        } finally {
          if (mounted) {
            _setRoundLoading(roundIndex, false);
          }
        }
      },
    );
  }

  /// Round one of a floating-teams event: no pairing system to pick, because
  /// teams are redrawn every round and so carry nothing for Swiss to seed on.
  Widget _floatingRoundOneSetup({
    required LeagueEventProvider value,
    required int roundIndex,
    required bool isLoading,
  }) {
    final int playerCount = value.checkedInPlayers.length;
    // Three is the floor: two of them pair up and the third plays them alone.
    final bool canSetup = playerCount >= 3;

    return Expanded(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: context.appColors.secondary.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            children: [
              AppText.body('Floating teams', fontWeight: FontWeight.bold),
              const VerticalGap.small(),
              AppText.bodySmall(
                'Teams are drawn fresh for every round, so there is no team '
                'setup step. Nobody partners the same player twice until every '
                'combination has been used, and the leaderboard is per player.',
              ),
              const VerticalGap.small(),
              if (!canSetup)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: AppText.bodySmall(
                      'Need at least 3 checked-in players to draw teams.',
                      fontWeight: FontWeight.bold,
                      color: context.appColors.error,
                    ),
                  ),
                ),
              AppButton.primary(
                isLoading: isLoading,
                disabled: !canSetup,
                icon: Icons.shuffle,
                label: 'Draw teams and set up Round 1',
                onPressed: () async {
                  if (!canSetup || _isRoundLoading(roundIndex)) return;
                  _setRoundLoading(roundIndex, true);
                  try {
                    await value.setPairingMode(PairingMode.float);
                    await value.generateMatchesForRound(roundIndex);
                  } finally {
                    if (mounted) {
                      _setRoundLoading(roundIndex, false);
                    }
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<LeagueEventProvider>(
      builder: (context, value, _) {
        return Expanded(
          child: value.finished
              ? SingleChildScrollView(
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
                        onTap: () => finishEventWithProgress(context, value),
                        icon: value.finished ? Icons.lock_open : Icons.lock,
                        label: value.finished ? 'Reopen Event' : 'Finish Event',
                      ),
                    ],
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (value.rounds > 1) ...[
                      Semantics(
                        label:
                            'Round ${pageIndex + 1} of ${value.rounds}. '
                            'Swipe sideways for other rounds.',
                        child: CarouselIndicator(
                          count: value.rounds,
                          activeIndex: pageIndex,
                          activeColor: context.appColors.textPrimary,
                          inactiveColor: context.appColors.textMuted,
                        ),
                      ),
                      const VerticalGap.small(),
                    ],
                    Expanded(
                      child: PageView.builder(
                        controller: pageController,
                        itemCount: value.rounds,
                        onPageChanged: (value) {
                          updatePageIndex(value);
                        },
                        itemBuilder: (context, index) {
                          List<CornholeMatch>? matches =
                              value.matchesPerRound[index];
                          final int playerCount = value.checkedInPlayers.length;
                          // Floating teams do not exist until the round is
                          // drawn, so count the teams this round will produce:
                          // pairs, plus a lone player where the count is odd.
                          final int teamCount = value.isFloatingTeams
                              ? (playerCount + 1) ~/ 2
                              : value.isDoubles
                              ? _teamCountFor(value.checkedInPlayers)
                              : playerCount;
                          final int pairingCount = value.isDoubles
                              ? teamCount
                              : playerCount;
                          final PairingMode pairingMode = value.pairingMode;
                          final bool isRoundLoading = _isRoundLoading(index);
                          // Derived flags/values
                          final bool showRoundOneChooser =
                              index == 0 &&
                              !isRoundLoading &&
                              (matches == null || matches.isEmpty);
                          final int totalMatches = matches?.length ?? 0;
                          final int finishedMatches = matches == null
                              ? 0
                              : matches
                                    .where((m) => m.finished ?? false)
                                    .length;
                          final bool ongoing = value.currentRound == index + 1;
                          final bool eventStarted =
                              value.activeEvent?.started ?? false;
                          final bool matchesHavePutts =
                              matches?.any((m) {
                                final p1 =
                                    m.player1['sequences'] as List<dynamic>? ??
                                    const [];
                                final p2 =
                                    m.player2['sequences'] as List<dynamic>? ??
                                    const [];
                                return p1.isNotEmpty || p2.isNotEmpty;
                              }) ??
                              false;
                          final bool canStart =
                              !showRoundOneChooser && totalMatches > 0;
                          // Until round 1 has started, the page is a
                          // checklist: check in, teams, pairing, start.
                          if (index == 0 &&
                              !eventStarted &&
                              !matchesHavePutts) {
                            return Padding(
                              padding: EdgeInsets.only(
                                left: context.appDimensions.paddingPage.left,
                                right: context.appDimensions.paddingPage.right,
                                bottom: 8,
                              ),
                              child: _roundOneChecklist(
                                value: value,
                                matches: matches ?? const <CornholeMatch>[],
                                entrantCount: pairingCount,
                                isLoading: isRoundLoading,
                              ),
                            );
                          }

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (!(showRoundOneChooser && index == 0))
                                _roundHeader(
                                  roundIndex: index,
                                  playerCount: pairingCount,
                                  mode: pairingMode,
                                  rrEpochStartRound: value.rrEpochStartRound,
                                  rrEpochSize: value.rrEpochSize,
                                  previewMode: showRoundOneChooser
                                      ? (value.isFloatingTeams
                                            ? PairingMode.float
                                            : _modeForChoice(
                                                _currentChoiceForN(
                                                  pairingCount,
                                                ),
                                              ))
                                      : null,
                                ),
                              if (showRoundOneChooser)
                                _roundOneChooser(
                                  playerCount: pairingCount,
                                  value: value,
                                  roundIndex: index,
                                  isLoading: isRoundLoading,
                                )
                              else ...[
                                Builder(
                                  builder: (context) {
                                    // Earlier rounds are history: later rounds
                                    // were paired from them, so setting one up
                                    // again is never offered.
                                    if (index < value.rounds - 1) {
                                      return TdSetupSummary(
                                        items: [
                                          TdSetupItem.format(
                                            context,
                                            value,
                                            index,
                                          ),
                                        ],
                                      );
                                    }
                                    final bool drawn =
                                        matches != null && matches.isNotEmpty;
                                    // The newest Swiss round with no fresh
                                    // pairing left was set up with rematches,
                                    // so a redo does the same instead of
                                    // being blocked (or, unblocked, finishing
                                    // the event because strict Swiss fails).
                                    final bool redoWithRematches =
                                        drawn &&
                                        pairingMode == PairingMode.swiss &&
                                        !value
                                            .canRegenerateCurrentSwissRoundCached;
                                    final bool canRedo =
                                        drawn &&
                                        !matchesHavePutts &&
                                        pairingCount >= 2 &&
                                        (redoWithRematches ||
                                            value
                                                .canRegenerateCurrentSwissRoundCached);

                                    Future<void> draw() async {
                                      if (_isRoundLoading(index)) return;
                                      _setRoundLoading(index, true);
                                      try {
                                        await value.generateMatchesForRound(
                                          index,
                                          allowRematches: redoWithRematches,
                                        );
                                      } finally {
                                        if (mounted) {
                                          _setRoundLoading(index, false);
                                        }
                                      }
                                    }

                                    // Once drawn, the matches and teams sit in
                                    // a quiet summary: redoing is for a late
                                    // arrival or a mistake, not a next step.
                                    // After the first score there is nothing
                                    // to redo, so the line goes away.
                                    final List<TdSetupItem> items = [
                                      TdSetupItem.format(context, value, index),
                                      if (value.isDoubles &&
                                          !value.isFloatingTeams)
                                        TdSetupItem.teams(context, value),
                                      if (canRedo)
                                        TdSetupItem(
                                          icon: Icons.shuffle,
                                          summary:
                                              '$totalMatches '
                                              '${totalMatches == 1 ? 'match' : 'matches'} drawn',
                                          issue: null,
                                          fixLabel: '',
                                          editLabel: value.isFloatingTeams
                                              ? 'Redraw'
                                              : 'Redo',
                                          onOpen: () => _confirmRedo(
                                            context,
                                            roundIndex: index,
                                            floating: value.isFloatingTeams,
                                            onConfirm: draw,
                                          ),
                                        ),
                                    ];
                                    return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        if (items.isNotEmpty)
                                          Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 16,
                                            ),
                                            child: TdSetupSummary(items: items),
                                          ),
                                        // A new round with nothing drawn yet:
                                        // drawing it is the next step.
                                        if (!drawn) ...[
                                          if (items.isNotEmpty)
                                            const VerticalGap.small(),
                                          Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 16,
                                            ),
                                            child: AppButton.primary(
                                              isLoading: isRoundLoading,
                                              disabled: pairingCount < 2,
                                              icon: Icons.shuffle,
                                              label: value.isFloatingTeams
                                                  ? 'Draw round ${index + 1}'
                                                  : 'Set up round ${index + 1} matches',
                                              onPressed: draw,
                                            ),
                                          ),
                                          if (pairingCount < 2)
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                top: 6,
                                              ),
                                              child: AppText.bodySmall(
                                                value.isFloatingTeams
                                                    ? 'Need at least 3 checked-in players to draw teams.'
                                                    : 'Need at least 2 checked-in ${value.isDoubles ? 'teams' : 'players'} to set up matches.',
                                                color:
                                                    context.appColors.textMuted,
                                                textAlign: TextAlign.center,
                                              ),
                                            ),
                                        ],
                                      ],
                                    );
                                  },
                                ),
                              ],
                              const VerticalGap.small(),
                              Center(
                                child: AppText.bodySmall(
                                  'Matches: $finishedMatches / $totalMatches finished',
                                ),
                              ),
                              const VerticalGap.tiny(),
                              if (!showRoundOneChooser)
                                Expanded(
                                  child: isRoundLoading
                                      ? Container()
                                      : totalMatches == 0
                                      ? const Center(
                                          child: Text(
                                            'No matches for this round.',
                                          ),
                                        )
                                      : _matchesList(matches!, index),
                                ),
                              const VerticalGap.small(),
                              if (index == value.rounds - 1 &&
                                  totalMatches > 0 &&
                                  finishedMatches == totalMatches)
                                // The newest round is fully scored: advise on
                                // stopping, with the next round and Finish event.
                                ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxHeight:
                                        MediaQuery.sizeOf(context).height *
                                        0.55,
                                  ),
                                  child: SingleChildScrollView(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                    ),
                                    child: CornholeNextStepCard(
                                      value: value,
                                      index: index,
                                      entrantCount: pairingCount,
                                      pageController: pageController,
                                    ),
                                  ),
                                )
                              else ...[
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  child: _playPauseButton(
                                    context: context,
                                    ongoing: ongoing,
                                    eventStarted: eventStarted,
                                    canStart: canStart,
                                    value: value,
                                    roundIndex: index,
                                  ),
                                ),
                                const VerticalGap.small(),
                                // Disable "Create next round" when Swiss next-round feasibility is false
                                // RR is always allowed; only gate Swiss using the cached provider flag
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  child: Builder(
                                    builder: (context) {
                                      final bool allowNewRound =
                                          value.pairingMode !=
                                              PairingMode.swiss ||
                                          value.canGenerateNextRoundCached;
                                      return IgnorePointer(
                                        ignoring: !allowNewRound,
                                        child: Opacity(
                                          opacity: allowNewRound ? 1.0 : 0.5,
                                          child: CornholeCreateNewRound(
                                            value: value,
                                            index: index,
                                            pageController: pageController,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ],
                              const VerticalGap.small(),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
        );
      },
    );
  }
}
