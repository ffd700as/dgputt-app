import 'package:dgputt/models/single_event_models.dart';

/// The shortcut offered on an upcoming event row on the leagues page.
///
/// Mirrors the primary action the player would find inside the event.
enum UpcomingEventAction {
  /// Not registered yet, and registration is open.
  register,

  /// Registered, check-in is open and the player has not checked in.
  checkIn,

  /// The event has started.
  ongoing,

  /// The event is over.
  finished,

  /// Nothing to offer, e.g. registered and waiting for check-in to open.
  none,
}

/// Events store "no limit" as this sentinel rather than as a null.
const int _noPlayerLimit = 9999999;

/// Whether check-in is open, mirroring `EventTimerService.setupEventTimer`:
/// the quarter hour before the start time, and from the start onwards.
bool upcomingEventCheckInOpen({
  required SingleEventInstance event,
  required DateTime now,
}) {
  if (!event.resolvedCheckInMode.playersCheckInThemselves) return false;
  if (event.finished == true) return false;

  final DateTime? date = event.parsedDate;
  if (date == null) return false;

  final DateTime opens = date.subtract(const Duration(minutes: 15));
  if (now.isAfter(opens) && now.isBefore(date)) return true;
  return event.started == true || !now.isBefore(date);
}

/// Whether the event is full, so nobody else can register.
bool upcomingEventIsFull(SingleEventInstance event) {
  final int? limit = event.limit;
  if (limit == null || limit >= _noPlayerLimit) return false;
  return (event.playerCount ?? 0) >= limit;
}

/// Resolves which shortcut an upcoming event row should show.
///
/// The event's own state comes first: an event that is over reports Finished,
/// and one that is under way reports Ongoing rather than inviting anyone to
/// register. Checking in outranks Ongoing, since a registered player still
/// needs that shortcut after the start.
UpcomingEventAction resolveUpcomingEventAction({
  required SingleEventInstance event,
  required bool registered,
  required bool checkedIn,
  required DateTime now,
}) {
  if (event.finished == true) return UpcomingEventAction.finished;

  if (registered &&
      !checkedIn &&
      upcomingEventCheckInOpen(event: event, now: now)) {
    return UpcomingEventAction.checkIn;
  }

  if (event.started == true) return UpcomingEventAction.ongoing;

  // Registration must be explicitly open: entries cached before this flag
  // existed read as closed until the cache is next written.
  if (!registered &&
      event.registration == true &&
      !upcomingEventIsFull(event)) {
    return UpcomingEventAction.register;
  }

  return UpcomingEventAction.none;
}
