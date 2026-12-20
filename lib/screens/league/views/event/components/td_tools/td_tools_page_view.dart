import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/screens/league/views/event/shared/td_tools/td_event_summary.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/screens/league/views/event/shared/td_tools/td_tools_event_actions.dart';
import 'package:dgputt/design_system/carousel_indicator.dart';
import 'package:dgputt/screens/league/views/event/shared/td_tools/td_round_status_card.dart';
import 'package:dgputt/screens/league/views/event/shared/td_tools/td_setup_summary.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/create_new_round.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/delete_round.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/round_time_label.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/edit_scores.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/save_rounds.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/start_round.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/td_round_one_setup.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/td_tools_groups_status.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/td_tools_player_status.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/finish_event_flow.dart';
import 'package:dgputt/services/league/round_save_result.dart';

// Page view including groups / player status etc.

class TdToolsPageView extends StatefulWidget {
  const TdToolsPageView({super.key});

  @override
  State<TdToolsPageView> createState() => _TdToolsPageViewState();
}

class _TdToolsPageViewState extends State<TdToolsPageView> {
  late PageController pageController = PageController(initialPage: pageIndex);

  late LeagueEventProvider leagueEventProvider;
  late int pageIndex;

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

  @override
  Widget build(BuildContext context) {
    return Consumer<LeagueEventProvider>(
      builder: (context, value, _) {
        final bool isFlexEvent = value.eventType == EventType.flex;
        // A Classic event with groups turned off runs like a Flex event
        // without groups: no group setup, and per-player status instead.
        final bool usesTdGroups = !isFlexEvent && value.allowsGrouping;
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
                    if (isFlexEvent && value.flexWindowClosed)
                      _FlexEndedBanner(value: value),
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
                        onPageChanged: (i) => setState(() => pageIndex = i),
                        itemBuilder: (context, index) => _roundPage(
                          context,
                          value,
                          index,
                          isFlexEvent: isFlexEvent,
                          usesTdGroups: usesTdGroups,
                        ),
                      ),
                    ),
                  ],
                ),
        );
      },
    );
  }

  Widget _roundPage(
    BuildContext context,
    LeagueEventProvider value,
    int index, {
    required bool isFlexEvent,
    required bool usesTdGroups,
  }) {
    final colors = context.appColors;
    final bool saved = value.roundFinished(index);
    final bool missingStatistics = playersMissingStatistics(
      value.checkedInPlayers,
      index,
    ).isNotEmpty;
    final bool live = isFlexEvent
        ? value.currentRound != 0
        : value.currentRound == index + 1;
    final bool isLast = index == value.rounds - 1;
    final int checkedIn = value.checkedInPlayers.length;
    final int registered = value.players.length;

    final String title;
    final String subtitle;
    final IconData icon;
    final Color accent;
    if (saved) {
      title = 'Round ${index + 1} saved';
      subtitle = missingStatistics
          ? 'Some players\' statistics are missing.'
          : 'Scores are saved to players\' profiles.';
      icon = Icons.task_alt;
      accent = colors.success;
    } else if (live) {
      title = isFlexEvent
          ? 'Round ${index + 1} is open'
          : 'Round ${index + 1} is live';
      subtitle = isFlexEvent
          ? 'Players can play this round until you save it.'
          : usesTdGroups
          ? 'Groups are putting. Follow them below.'
          : 'Players are putting. Follow them below.';
      icon = Icons.play_circle_outline;
      accent = colors.primary;
    } else {
      title = isFlexEvent
          ? 'Round ${index + 1} is paused'
          : 'Round ${index + 1} is waiting to start';
      final String ready = value.isDoubles && !value.allDoublesPaired
          ? 'Make teams before starting.'
          : usesTdGroups && !value.groupsReady(index)
          ? 'Set up groups before starting.'
          : 'Ready to start.';
      subtitle = '$checkedIn of $registered checked in. $ready';
      icon = Icons.schedule;
      accent = colors.warning;
    }

    final bool classic = value.eventType == EventType.classic && !isFlexEvent;

    // Before a Classic event's first start, the page is a checklist that
    // walks the TD through check-in, teams and groups in order.
    if (classic && index == 0 && !value.started && !saved && !live) {
      return Padding(
        padding: EdgeInsets.only(
          left: context.appDimensions.paddingPage.left,
          right: context.appDimensions.paddingPage.right,
          bottom: 8,
        ),
        child: TdRoundOneSetup(value: value, usesTdGroups: usesTdGroups),
      );
    }
    // The card holds only what acts on the round itself; setting up who
    // plays (groups, teams) sits in its own row underneath.
    final List<Widget> actions = [
      StartRound(value: value, index: index, isFlexEvent: isFlexEvent),
      EditScores(value: value, index: index),
    ];
    final List<TdSetupItem> setup = [
      if (value.eventFormat == EventFormat.stations)
        TdSetupItem.format(context, value, index),
      if (classic && usesTdGroups && !saved)
        TdSetupItem.groups(context, value, index),
      if (value.isDoubles && (classic || isFlexEvent))
        TdSetupItem.teams(context, value),
    ];

    final bool showsStatus =
        value.displayGroupsStatus(index + 1) ||
        isFlexEvent ||
        _showsClassicPlayerStatus(value, index, usesTdGroups);

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: context.appDimensions.paddingPage.left,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TdRoundStatusCard(
            title: title,
            subtitle: subtitle,
            icon: icon,
            accent: accent,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!isFlexEvent) RoundTimeLabel(value: value, index: index),
                DeleteRound(
                  value: value,
                  index: index,
                  pageController: pageController,
                  updatePageIndex: updatePageIndex,
                ),
              ],
            ),
            actions: actions,
          ),
          if (setup.isNotEmpty) ...[
            const VerticalGap.small(),
            TdSetupSummary(items: setup),
          ],
          Expanded(
            child: showsStatus
                ? Container(
                    margin: const EdgeInsets.symmetric(vertical: 16),
                    decoration: BoxDecoration(
                      color: colors.surfaceMuted,
                      borderRadius: BorderRadius.circular(
                        context.appDimensions.radiusCard,
                      ),
                    ),
                    child: usesTdGroups
                        ? TdToolsGroupsStatus(value: value, index: index)
                        : TdToolsPlayerStatus(value: value, index: index),
                  )
                : const SizedBox.shrink(),
          ),
          if (missingStatistics) ...[
            SaveRounds.missingStatistics(value: value, index: index),
            const VerticalGap.small(),
          ],
          if (!isFlexEvent && saved && isLast)
            _NextStepCard(
              value: value,
              index: index,
              pageController: pageController,
            )
          else if (saved && isLast)
            // Flex players finish whenever they like, so everyone being done
            // must not stop the TD from opening another round.
            CreateNewRound(
              value: value,
              index: index,
              pageController: pageController,
            )
          else if (!saved) ...[
            SaveRounds(value: value, index: index),
            if (!isFlexEvent && !live) ...[
              const VerticalGap.tiny(),
              AppText.label(
                'Start round ${index + 1} to save its scores.',
                textAlign: TextAlign.center,
                color: colors.textMuted,
              ),
            ],
            if (isFlexEvent) ...[
              const VerticalGap.small(),
              CreateNewRound(
                value: value,
                index: index,
                pageController: pageController,
              ),
            ],
          ],
          const VerticalGap.small(),
        ],
      ),
    );
  }

  /// A Classic round without groups shows each player's progress while it is
  /// the current round, like a Flex event without groups.
  bool _showsClassicPlayerStatus(
    LeagueEventProvider value,
    int index,
    bool usesTdGroups,
  ) {
    if (usesTdGroups || value.eventType == EventType.flex) return false;
    return value.currentRound == index + 1 &&
        !value.finished &&
        !value.areCurrentRoundFinished;
  }
}

/// Tells the TD a Flex event's end time has passed and offers to finish it.
/// Players can no longer start rounds, but nothing is rated or published
/// until the TD finishes.
class _FlexEndedBanner extends StatelessWidget {
  const _FlexEndedBanner({required this.value});

  final LeagueEventProvider value;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: context.appDimensions.paddingCard,
      decoration: BoxDecoration(
        color: context.appColors.warning.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppText.body('The end time has passed', fontWeight: FontWeight.bold),
          const VerticalGap.tiny(),
          AppText.bodySmall(
            'Players can no longer start a round. A round already started can '
            'still be saved. Finish the event to rate it and publish results.',
          ),
          const VerticalGap.small(),
          AppButton.primary(
            label: 'Finish event',
            onPressed: () => finishEventWithProgress(context, value),
          ),
        ],
      ),
    );
  }
}

/// Once the newest round is saved: create the next round or finish the event.
class _NextStepCard extends StatelessWidget {
  const _NextStepCard({
    required this.value,
    required this.index,
    required this.pageController,
  });

  final LeagueEventProvider value;
  final int index;
  final PageController pageController;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      padding: context.appDimensions.paddingCard,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
        border: Border.all(color: colors.surfaceMutedStrong),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          AppText.body('What\'s next?', fontWeight: FontWeight.bold),
          const VerticalGap.small(),
          CreateNewRound(
            value: value,
            index: index,
            pageController: pageController,
          ),
          const VerticalGap.small(),
          AppButton.outlined(
            label: 'Finish event',
            icon: Icons.flag_outlined,
            onPressed: () => finishEventWithProgress(context, value),
          ),
          const VerticalGap.tiny(),
          AppText.label(
            'Finishing locks the results. You can reopen it from the menu.',
            textAlign: TextAlign.center,
            color: colors.textMuted,
          ),
        ],
      ),
    );
  }
}
