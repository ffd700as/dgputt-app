import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/providers/league/leagues_provider.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/screens/league/views/event/views/registration/components/division_selection_dialog.dart';
import 'package:dgputt/screens/league/views/event/views/registration/components/enter_pin_dialog.dart';
import 'package:dgputt/utils/upcoming_event_action.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Width every state occupies, so a row keeps its size whichever action,
/// status or nothing at all is shown.
const double _actionWidth = 64;

/// Height of the action slot. Together with [_actionWidth] this renders the
/// standard compact button at roughly 70% of its size.
const double _actionHeight = 28;

/// What a completed action leaves the player as, used to update the row.
class UpcomingEventOutcome {
  const UpcomingEventOutcome({
    required this.registered,
    this.checkedIn = false,
  });

  final bool registered;
  final bool checkedIn;
}

/// Shortcut to an upcoming event's primary action, shown on its leagues row.
///
/// Register and Check in act on the event without leaving the leagues page.
/// Ongoing and Finished are read-only state.
class UpcomingEventActionButton extends StatefulWidget {
  const UpcomingEventActionButton({super.key, required this.item});

  final UpcomingLeagueEvent item;

  @override
  State<UpcomingEventActionButton> createState() =>
      _UpcomingEventActionButtonState();
}

class _UpcomingEventActionButtonState extends State<UpcomingEventActionButton> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    if (_busy) {
      return const SizedBox(
        width: _actionWidth,
        height: _actionHeight,
        child: Center(
          child: SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator.adaptive(strokeWidth: 2),
          ),
        ),
      );
    }

    final UpcomingLeagueEvent item = widget.item;
    final UpcomingEventAction action = resolveUpcomingEventAction(
      event: item.event,
      registered: item.registered,
      checkedIn: item.checkedIn,
      now: DateTime.now(),
    );

    switch (action) {
      case UpcomingEventAction.register:
        return _button('Register', _register);
      case UpcomingEventAction.checkIn:
        return _button('Check In', _checkIn);
      case UpcomingEventAction.ongoing:
        return _status('Ongoing', context.appColors.success);
      case UpcomingEventAction.finished:
        return _status('Finished', context.appColors.textMuted);
      case UpcomingEventAction.none:
        return const SizedBox(width: _actionWidth, height: _actionHeight);
    }
  }

  Widget _button(String label, VoidCallback onPressed) {
    return SizedBox(
      width: _actionWidth,
      height: _actionHeight,
      // The button lays itself out at its natural size, so the label always
      // fits, and is then scaled down into the slot.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: AppButton.secondary(
          label: label,
          size: AppButtonSize.compact,
          onPressed: onPressed,
        ),
      ),
    );
  }

  Widget _status(String label, Color color) {
    return SizedBox(
      width: _actionWidth,
      height: _actionHeight,
      child: Center(
        child: AppText.label(
          label,
          color: color,
          fontWeight: FontWeight.bold,
          textAlign: TextAlign.center,
          maxLines: 1,
        ),
      ),
    );
  }

  /// Points the shared providers at this event so the event's own actions can
  /// run from here. Returns null when the event is no longer reachable.
  Future<LeagueEventProvider?> _activateEvent({
    required ActiveLeagueProvider activeLeagueProvider,
    required LeagueEventProvider eventProvider,
  }) async {
    await activeLeagueProvider.setActiveLeague(widget.item.league);

    final DatabaseReference? leagueRef = activeLeagueProvider.leagueRef;
    final List<LeagueEvent> events =
        activeLeagueProvider.eventSummaries ?? const <LeagueEvent>[];
    final int index = events.indexWhere(
      (event) => event.id == widget.item.event.id,
    );
    if (index == -1 || leagueRef == null || !mounted) return null;

    await eventProvider.setActiveEvent(events[index], leagueRef, context);
    return mounted ? eventProvider : null;
  }

  /// Runs one of the event's actions, then reports the new registration
  /// state so the row's button updates.
  ///
  /// [outcome] is read after the action and says what the row should show;
  /// null means the action did not change anything.
  Future<void> _run(
    Future<UpcomingEventOutcome?> Function(
      LeagueEventProvider eventProvider,
      LeagueInstance? league,
    )
    action,
  ) async {
    if (_busy) return;
    final activeLeagueProvider = context.read<ActiveLeagueProvider>();
    final leaguesProvider = context.read<LeaguesProvider>();
    final eventProvider = context.read<LeagueEventProvider>();
    final String leagueId = widget.item.league.id ?? '';

    setState(() => _busy = true);
    try {
      final LeagueEventProvider? active = await _activateEvent(
        activeLeagueProvider: activeLeagueProvider,
        eventProvider: eventProvider,
      );
      if (active == null) {
        if (mounted) {
          showErrorSnackbar(
            'Event unavailable',
            'This event could not be opened. Refresh the page and try again.',
            context,
          );
        }
        return;
      }
      final UpcomingEventOutcome? outcome = await action(
        active,
        activeLeagueProvider.activeLeague,
      );
      if (outcome != null && leagueId.isNotEmpty) {
        // Update from the action's own result: re-reading the roster here can
        // come back holding the event node, since activating the event
        // attaches a listener to it.
        leaguesProvider.setUpcomingRegistration(
          leagueId,
          registered: outcome.registered,
          checkedIn: outcome.checkedIn,
        );
      }
    } catch (error) {
      if (mounted) {
        showErrorSnackbar('Something went wrong', '$error', context);
      }
    } finally {
      // This shortcut never opens the event screen, so nothing else would
      // ever detach the listener that activating the event attached: it would
      // stay live for the rest of the session, streaming an event the player
      // is not looking at. Detaching before the roster read also lets that
      // read fetch `_players/{uid}` itself rather than coming back holding
      // the whole event node.
      await eventProvider.stopListeningToEventChanges();
      if (leagueId.isNotEmpty) {
        await leaguesProvider.refreshUpcomingRegistration(leagueId);
      }
      if (mounted) setState(() => _busy = false);
    }
  }

  void _register() {
    // Same gates as the event's own Register button: PIN first, then division.
    _run((eventProvider, league) async {
      if (league?.usePin == true) {
        await showDialog<void>(
          context: context,
          builder: (_) => EnterPinDialog(leagueEventProvider: eventProvider),
        );
        // The dialog registers on a correct PIN and does nothing otherwise.
        return eventProvider.registered
            ? const UpcomingEventOutcome(registered: true)
            : null;
      }

      String? division;
      if (eventProvider.divisionsEnabled && !eventProvider.isDoubles) {
        division = await pickDivisionForEvent(
          context: context,
          provider: eventProvider,
        );
        if (division == null) return null;
      }

      final String? uid = eventProvider.uid;
      if (uid == null) return null;
      await eventProvider.joinEvent(
        uid,
        false,
        false,
        eventProvider.rounds,
        division: division,
      );
      return const UpcomingEventOutcome(registered: true);
    });
  }

  void _checkIn() {
    _run((eventProvider, _) async {
      await eventProvider.playerCheckInOut();
      return const UpcomingEventOutcome(registered: true, checkedIn: true);
    });
  }
}
