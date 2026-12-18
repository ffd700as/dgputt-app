import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/services/league/field_results_rating_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Finish or reopen an event from a TD control, with a confirmation first, the
/// screen held while ratings are written, and a plain statement of what
/// happened afterwards.
///
/// Both directions are consequential enough to confirm: finishing writes
/// ratings for everyone who played and pops a card to them, and reopening
/// unlocks results the field can already have seen.
Future<void> finishEventWithProgress(
  BuildContext context,
  LeagueEventProvider value,
) async {
  final bool reopening = value.finished;
  final bool confirmed = await _confirm(context, reopening: reopening);
  if (!confirmed || !context.mounted) return;

  final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
  // The league holds its own copy of every event, read once when the league
  // was opened. Finishing or reopening changes what the leaderboard counts,
  // so that copy has to be brought up to date or the change is invisible
  // until the league is opened again.
  final ActiveLeagueProvider activeLeague = context
      .read<ActiveLeagueProvider>();

  if (reopening) {
    value.changeEventFinishedState(EventState.ongoing);
    await activeLeague.refreshLeagueData(false);
    messenger.showSnackBar(
      SnackBar(
        content: AppText.body(
          'Event reopened. Ratings already applied stay as they are until you '
          'finish again.',
        ),
      ),
    );
    return;
  }

  // The work starts here, but the barrier owns when it closes: the dialog pops
  // itself with its own context once the future completes. Popping from out
  // here raced the dialog's own push, so a fast finish showed no spinner at
  // all and could pop the wrong route.
  final Future<FieldRatingRunSummary> work = value.setEventFinishedState(
    EventState.finished,
  );
  await _showProgressBarrier(context, work);

  final FieldRatingRunSummary summary = await work;
  await activeLeague.refreshLeagueData(false);
  messenger.showSnackBar(
    SnackBar(content: AppText.body(finishOutcomeMessage(summary))),
  );
}

/// What the TD is told after finishing.
///
/// Never silent. A finish that rated nothing says why, so a working event with
/// rating switched off cannot be mistaken for a broken one.
String finishOutcomeMessage(FieldRatingRunSummary summary) {
  switch (summary.reason) {
    case FieldRatingSkipReason.ratingDisabled:
      return 'Event finished. Putting rating is off for this event, so no '
          'ratings changed.';
    case FieldRatingSkipReason.notFieldEvent:
      return 'Event finished.';
    case FieldRatingSkipReason.noRequiredPutts:
      return 'Event finished. No ratings changed: the format has no required '
          'putts.';
    case FieldRatingSkipReason.noPlayedRounds:
      return 'Event finished. No ratings changed: no finished rounds to rate '
          'yet.';
    case FieldRatingSkipReason.none:
      break;
  }

  if (!summary.didRate) {
    // A re-finish with no score edits: the ratings already stood.
    return 'Event finished. Ratings were already up to date.';
  }
  final String players = summary.playersRated == 1 ? 'player' : 'players';
  final String rounds = summary.roundsRated == 1 ? 'round' : 'rounds';
  return 'Ratings updated for ${summary.playersRated} $players across '
      '${summary.roundsRated} $rounds.';
}

Future<bool> _confirm(BuildContext context, {required bool reopening}) async {
  final bool? answer = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: context.appColors.surface,
      title: AppText.body(
        reopening ? 'Reopen event?' : 'Finish event?',
        fontWeight: FontWeight.bold,
      ),
      content: AppText.bodySmall(
        reopening
            ? 'Players will be able to enter scores again. Ratings already '
                  'applied stay as they are, and are only corrected when you '
                  'finish the event again.'
            : 'Results will be locked. Every player who played gets their '
                  'rating updated and a result card.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: AppText.body('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: AppText.body(
            reopening ? 'Reopen' : 'Finish',
            fontWeight: FontWeight.bold,
            color: context.appColors.ctaPrimary,
          ),
        ),
      ],
    ),
  );
  return answer ?? false;
}

/// A blocking spinner that closes itself when [work] completes.
Future<void> _showProgressBarrier(BuildContext context, Future<void> work) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      // Captured now, while the dialog's element is alive; the future may
      // complete long after this build.
      final NavigatorState dialogNavigator = Navigator.of(dialogContext);
      work.whenComplete(() {
        if (dialogNavigator.mounted && dialogNavigator.canPop()) {
          dialogNavigator.pop();
        }
      });
      return PopScope(
        canPop: false,
        child: Center(
          child: Card(
            color: context.appColors.surface,
            child: Padding(
              padding: context.appDimensions.paddingCard,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator.adaptive(),
                  const VerticalGap.medium(),
                  AppText.body('Updating ratings…'),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
