import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/components/loading_dialog.dart';
import 'package:dgputt/components/success_snackbar.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/providers/league/leagues_provider.dart';
import 'package:dgputt/services/league/league_next_event_service.dart';
import 'package:dgputt/services/league/league_transfer_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Moves every event of the open league into another league the player
/// runs, checks the copy, and deletes the open league once it checks out.
///
/// [screenContext] is the Edit League form's context. On success the same
/// routes are closed as after deleting a league, since the league is gone.
Future<void> showTransferEventsSheet(BuildContext screenContext) async {
  final ActiveLeagueProvider leagueProvider = screenContext
      .read<ActiveLeagueProvider>();
  final LeaguesProvider leaguesProvider = screenContext.read<LeaguesProvider>();
  final LeagueInstance? source = leagueProvider.activeLeague;
  final String? sourceId = source?.id;
  final String? uid = FirebaseAuth.instance.currentUser?.uid;
  if (sourceId == null || uid == null) return;

  final LeagueTransferService service = LeagueTransferService();

  final Object? picked = await bottomSheetScrollcontrolled(
    context: screenContext,
    header: 'Move events',
    height: 0.8,
    content: <Widget>[
      _TargetLeaguePicker(
        load: service.leaguesAdministeredBy(
          uid: uid,
          excludeLeagueId: sourceId,
          candidates: leaguesProvider.leagues,
        ),
      ),
    ],
  );
  if (picked is! LeagueInstance || !screenContext.mounted) return;
  final LeagueInstance target = picked;

  int eventCount;
  try {
    eventCount = await service.countEvents(sourceId);
  } catch (_) {
    eventCount = -1;
  }
  if (!screenContext.mounted) return;

  final bool confirmed = await _confirmTransfer(
    screenContext,
    sourceTitle: source?.title ?? 'this league',
    targetTitle: target.title ?? 'the selected league',
    eventCount: eventCount,
  );
  if (!confirmed || !screenContext.mounted) return;

  final NavigatorState navigator = Navigator.of(screenContext);
  showLoadingDialog(
    context: screenContext,
    title: 'Moving events',
    spinnerColor: screenContext.appColors.primary,
  );

  final LeagueTransferResult result = await service.transferEvents(
    sourceLeagueId: sourceId,
    targetLeagueId: target.id!,
  );

  if (!result.verified) {
    navigator.pop(); // close loading dialog
    if (screenContext.mounted) {
      await _showTransferFailed(screenContext, result);
    }
    return;
  }

  final bool deleted = await leagueProvider.deleteLeague();
  navigator.pop(); // close loading dialog

  // The target league gained events, so its cached next event may have moved.
  await LeagueNextEventService().tryRefreshNextEvent(target.id);

  if (!deleted) {
    if (screenContext.mounted) {
      showErrorSnackbar(
        'Events moved, league not deleted',
        'All ${result.eventCount} events are in ${target.title}. '
            'Delete this league from Edit League.',
        screenContext,
      );
    }
    return;
  }

  // Same routes as after a plain delete: the edit sheet's inner sheet, the
  // edit sheet, and the league screen.
  navigator.pop();
  navigator.pop();
  navigator.pop();
  WidgetsBinding.instance.addPostFrameCallback(
    (_) => leagueProvider.clearDeletedLeague(),
  );
  await leaguesProvider.initLeagues();

  if (screenContext.mounted) {
    showSuccessSnackbar(
      'Events moved',
      '${result.eventCount} events moved to ${target.title}. '
          'The old league was deleted.',
      screenContext,
    );
  }
}

Future<bool> _confirmTransfer(
  BuildContext context, {
  required String sourceTitle,
  required String targetTitle,
  required int eventCount,
}) async {
  final String count = eventCount < 0
      ? 'All events'
      : eventCount == 1
      ? '1 event'
      : '$eventCount events';
  final bool? confirmed = await showDialog<bool>(
    context: context,
    builder: (BuildContext ctx) => AlertDialog(
      title: AppText.heading2('Move events?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          AppText.body(
            '$count from $sourceTitle will be moved to $targetTitle, '
            'with all players, rounds and results.',
          ),
          const VerticalGap.small(),
          AppText.body(
            'When every event is checked, $sourceTitle is deleted. '
            'Players following it are not moved over. '
            'This cannot be undone.',
            color: ctx.appColors.error,
          ),
        ],
      ),
      actions: <Widget>[
        AppButton.text(
          label: 'Cancel',
          onPressed: () => Navigator.of(ctx).pop(false),
        ),
        AppButton.destructive(
          label: 'Move and delete',
          onPressed: () => Navigator.of(ctx).pop(true),
        ),
      ],
    ),
  );
  return confirmed == true;
}

Future<void> _showTransferFailed(
  BuildContext context,
  LeagueTransferResult result,
) {
  final String detail =
      result.error ??
      '${result.mismatchedEventIds.length} of ${result.eventCount} events '
          'did not copy correctly.';
  return showDialog<void>(
    context: context,
    builder: (BuildContext ctx) => AlertDialog(
      title: AppText.heading2('Events not moved'),
      content: AppText.body(
        '$detail\n\nThis league was not deleted. Moving again is safe: it '
        'overwrites the earlier copies instead of adding duplicates.',
      ),
      actions: <Widget>[
        AppButton.text(label: 'OK', onPressed: () => Navigator.of(ctx).pop()),
      ],
    ),
  );
}

/// The leagues the player can move events to, one tap to pick.
class _TargetLeaguePicker extends StatelessWidget {
  const _TargetLeaguePicker({required this.load});

  final Future<List<LeagueInstance>> load;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<LeagueInstance>>(
      future: load,
      builder: (BuildContext context, AsyncSnapshot<List<LeagueInstance>> snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator.adaptive()),
          );
        }
        if (snap.hasError) {
          return AppText.body(
            'Could not load your leagues. Check your connection and try again.',
            color: context.appColors.error,
          );
        }
        final List<LeagueInstance> leagues =
            snap.data ?? const <LeagueInstance>[];
        if (leagues.isEmpty) {
          return AppText.body(
            'You are not an admin of any other league. Create the league '
            'first, or ask its admin to add you.',
            color: context.appColors.textMuted,
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            AppText.bodySmall(
              'Pick the league to move every event to. '
              'Only leagues you are an admin of are listed.',
              color: context.appColors.textMuted,
            ),
            const VerticalGap.small(),
            for (final LeagueInstance league in leagues)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: AppText.body(
                  (league.title ?? '').isNotEmpty
                      ? league.title!
                      : 'Untitled league',
                  fontWeight: FontWeight.bold,
                ),
                subtitle: (league.location ?? '').isNotEmpty
                    ? AppText.bodySmall(
                        league.location!,
                        color: context.appColors.textMuted,
                      )
                    : null,
                trailing: Icon(
                  Icons.chevron_right,
                  color: context.appColors.textMuted,
                ),
                onTap: () => Navigator.of(context).pop(league),
              ),
          ],
        );
      },
    );
  }
}
