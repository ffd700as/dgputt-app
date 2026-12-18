import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/components/loading_dialog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class CornholeCreateNewRound extends StatelessWidget {
  final LeagueEventProvider value;
  final int index;
  final PageController pageController;

  const CornholeCreateNewRound({
    super.key,
    required this.value,
    required this.index,
    required this.pageController,
  });

  @override
  Widget build(BuildContext context) {
    final bool finished = value.roundFinished(index);
    final bool nextRoundNotCreated = index == (value.rounds - 1);
    final bool isSwiss = value.pairingMode == PairingMode.swiss;
    final bool swissFeasible = !isSwiss || value.canGenerateNextRoundCached;
    final bool canCreateNow = swissFeasible && finished && nextRoundNotCreated;

    String buttonLabel;
    if (!nextRoundNotCreated) {
      buttonLabel = 'Next round already exists';
    } else if (isSwiss && !swissFeasible) {
      buttonLabel = 'Not enough valid pairings yet';
    } else if (!finished) {
      buttonLabel = 'Finish all matches to continue';
    } else {
      buttonLabel = 'Create next round';
    }

    if (value.pairingMode == PairingMode.roundRobin) {
      final int playedInEpoch = (index - value.rrEpochStartRound + 1).clamp(
        0,
        value.rrEpochSize,
      );
      if (playedInEpoch >= value.rrEpochSize) {
        buttonLabel = 'Start new Round Robin Cycle';
      }
    }

    // Floating teams draw the teams and the matches in the same step, so the
    // button says so rather than promising a round of existing teams.
    if (value.isFloatingTeams && canCreateNow) {
      buttonLabel = 'Draw teams and create next round';
    }
    return AppButton.primary(
      disabled: !canCreateNow,
      icon: Icons.add_circle_outline,
      label: buttonLabel,
      onPressed: () {
        if (!canCreateNow) return;
        createNextCornholeRound(
          context: context,
          value: value,
          index: index,
          pageController: pageController,
        );
      },
    );
  }
}

/// Adds the round after [index], pairs it and moves the pager to it.
///
/// [allowRematches] is the TD's choice to keep a Swiss event going once every
/// fresh matchup is used up.
Future<void> createNextCornholeRound({
  required BuildContext context,
  required LeagueEventProvider value,
  required int index,
  required PageController pageController,
  bool allowRematches = false,
}) async {
  // The card that called this disappears as soon as the new round exists, so
  // its context is unmounted before the round is ready. Take the navigator
  // now, or the loading dialog is never closed and the app looks frozen.
  final NavigatorState navigator = Navigator.of(context);
  showLoadingDialog(
    context: context,
    title: value.isFloatingTeams
        ? 'Drawing Round ${index + 2}'
        : 'Creating Round ${index + 2}',
    spinnerColor: context.appColors.success,
  );

  await value.addRoundToEvent();

  // Auto-setup matches for the newly created round
  bool generated = false;
  try {
    await value.generateMatchesForRound(
      index + 1,
      allowRematches: allowRematches,
    );
    generated = true;
  } catch (_) {
    // If generation fails (e.g., not enough players), just proceed without blocking UI
  }

  if (generated) {
    final int nextRoundNumber =
        index + 2; // round numbers are 1-based in the DB
    if (value.currentRound != nextRoundNumber) {
      value.changeCurrentRoundState(nextRoundNumber);
    }
    if (!value.started) {
      value.startEvent();
    }
  }

  if (!navigator.mounted) return;
  navigator.pop();

  if (!pageController.hasClients) return;
  pageController.animateToPage(
    index + 1,
    duration: const Duration(milliseconds: 600),
    curve: Curves.easeInOut,
  );
}
