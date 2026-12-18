import 'package:dgputt/models/single_event_models.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/screens/league/views/event/event.dart';
import 'package:dgputt/services/compete/single_event_service.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Opens a single event by pushing it into the shared league event flow.
///
/// Shared by every entry point to a single event (featured carousel, list
/// rows and the find-event screen) so the standalone context is always set
/// up the same way.
Future<void> openSingleEvent(
  BuildContext context,
  SingleEventInstance event,
) async {
  final String? eventId = event.id;
  if (eventId == null) return;

  final activeLeagueProvider = context.read<ActiveLeagueProvider>();
  final DatabaseReference eventRef = FirebaseDatabase.instance
      .ref('_single_events')
      .child(eventId);

  // The row this was tapped from comes from the event's summary, which holds
  // what a row draws and nothing else. Who may administer the event, and
  // whether it is behind a PIN, live on the event itself and have to be read.
  // Getting this wrong opens PIN-gated events without asking for the PIN.
  final access = await SingleEventService().fetchEventAccess(eventId);
  if (!context.mounted) return;

  activeLeagueProvider.setStandaloneLeagueContext(
    title: event.title ?? 'Single Event',
    format: event.format,
    competitionType: event.toLeagueEvent().eventType,
    admins: access.admins,
    divisions: event.divisions,
    usePin: access.usePin,
    pin: access.pin,
    singleEventRef: eventRef,
  );

  await context.read<LeagueEventProvider>().setStandaloneEvent(
    event.toLeagueEvent(),
    eventRef,
    context,
  );

  if (!context.mounted) return;
  Navigator.push(context, MaterialPageRoute(builder: (_) => const NewEvent()));
}
