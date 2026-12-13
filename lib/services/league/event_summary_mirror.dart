import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';

/// Keeps an event's compact summary in step with the event itself.
///
/// Every event is stored twice: the full event, which grows with every roster
/// and score, and a small summary that lists and cards are drawn from. A list
/// that reads summaries never downloads a roster, which is the difference
/// between a league page costing 740KB and costing 9KB.
///
/// The summary lives beside whichever kind of event it describes:
///
/// ```
/// _single_events/{eventId}                  -> _singleEventsData/{eventId}
/// _leagues/{leagueId}/events/{eventId}      -> _leagueEventsData/{leagueId}/{eventId}
/// ```
///
/// [summaryRefFor] works the target out from the event's own location rather
/// than being told, so a caller cannot write an event and forget its summary
/// by passing the wrong id. Nothing here needs to know which kind of event it
/// is holding.
///
/// Summaries drift when a write path updates the event and not the summary.
/// That has happened before and is repaired by `tool/fix_event_summaries.js`,
/// which reports what it would change before changing it.
class EventSummaryMirror {
  const EventSummaryMirror._();

  /// Fields a summary carries, and so the only fields worth mirroring.
  ///
  /// Everything a list or card renders, plus the three that decide which
  /// section of the league page an event belongs in: [_currentRound],
  /// [_finished] and [_seasonId].
  static const Set<String> summaryKeys = <String>{
    'title',
    'date',
    'endDate',
    'description',
    'location',
    'locationData',
    'type',
    'format',
    'playerMode',
    'started',
    'finished',
    'archived',
    'isFeatured',
    'limit',
    'dstIndex',
    'divisionsEnabled',
    'divisions',
    'ratingEnabled',
    'playerCount',
    'currentRound',
    'seasonId',
  };

  static const String _currentRound = 'currentRound';
  static const String _finished = 'finished';
  static const String _seasonId = 'seasonId';

  /// Where the summary of the event at [eventPath] lives, or null when that
  /// path is not an event this knows how to summarise.
  ///
  /// Kept as a pure function of the path so it can be tested. Writing a
  /// summary to the wrong place would be silent: the row it belongs to would
  /// never update, and a row that should not exist would appear.
  static String? summaryPathFor(String eventPath) {
    final List<String> parts = eventPath
        .split('/')
        .where((String part) => part.isNotEmpty)
        .toList();

    // _single_events/{eventId}
    if (parts.length == 2 && parts[0] == '_single_events') {
      return '_singleEventsData/${parts[1]}';
    }

    // _leagues/{leagueId}/events/{eventId}
    if (parts.length == 4 && parts[0] == '_leagues' && parts[2] == 'events') {
      return '_leagueEventsData/${parts[1]}/${parts[3]}';
    }

    return null;
  }

  /// The summary belonging to [eventRef], or null when it has none.
  static DatabaseReference? summaryRefFor(DatabaseReference eventRef) {
    final String? path = summaryPathFor(eventRef.path);
    if (path == null) return null;
    return FirebaseDatabase.instance.ref(path);
  }

  /// The part of [patch] a summary cares about, or an empty map.
  static Map<String, Object?> summaryPartOf(Map<String, Object?> patch) {
    return <String, Object?>{
      for (final MapEntry<String, Object?> entry in patch.entries)
        if (summaryKeys.contains(entry.key)) entry.key: entry.value,
    };
  }

  /// Mirrors the summary-relevant part of [patch] onto [eventRef]'s summary.
  ///
  /// Does nothing when the patch touches nothing a summary holds, which is
  /// most writes: scores, groups and check-ins all leave it alone.
  ///
  /// Best-effort. A summary that fails to update is a stale row, repairable by
  /// the tool, and never a reason to fail the write it accompanies.
  static Future<void> mirrorPatch(
    DatabaseReference eventRef,
    Map<String, Object?> patch,
  ) async {
    final Map<String, Object?> summaryPatch = summaryPartOf(patch);
    if (summaryPatch.isEmpty) return;

    final DatabaseReference? summaryRef = summaryRefFor(eventRef);
    if (summaryRef == null) return;

    try {
      await summaryRef.update(summaryPatch);
    } catch (error) {
      if (kDebugMode) {
        debugPrint('Could not mirror event summary: $error');
      }
    }
  }

  /// The whole summary an event should have when it is created.
  ///
  /// [eventPayload] is the same map written to the event itself. Fields the
  /// summary does not hold are dropped, and the three sectioning fields are
  /// defaulted so a new event sorts correctly before anyone touches it.
  static Map<String, Object?> newSummaryFor(Map<String, Object?> eventPayload) {
    final Map<String, Object?> summary = summaryPartOf(eventPayload);
    summary[_currentRound] ??= 0;
    summary[_finished] ??= false;
    summary.putIfAbsent(_seasonId, () => null);
    return summary;
  }

  /// The one root update that writes a new event and its summary together.
  ///
  /// Creation is the one write where a missing summary is not a stale row but
  /// an invisible event: lists are drawn from summaries alone, so an event
  /// whose summary never landed cannot be opened, edited or deleted from
  /// anywhere in the app. Unlike a later patch, it cannot be repaired by
  /// noticing a row looks wrong, because there is no row.
  ///
  /// So the two go in a single update, which the database applies in full or
  /// not at all. A denied or dropped write then fails the creation, and the
  /// player is told, instead of leaving an event nobody can see.
  ///
  /// Null when [eventRef] is not an event that has a summary, leaving the
  /// caller to write the event on its own.
  static Map<String, Object?>? creationUpdateFor(
    DatabaseReference eventRef,
    Map<String, Object?> eventPayload,
  ) {
    return creationUpdateForPath(eventRef.path, eventPayload);
  }

  /// [creationUpdateFor] as a pure function of the event's path.
  ///
  /// Kept separate for the same reason as [summaryPathFor]: writing the two
  /// halves to the wrong keys would be silent, and this way it can be checked
  /// without a database.
  static Map<String, Object?>? creationUpdateForPath(
    String eventPath,
    Map<String, Object?> eventPayload,
  ) {
    final String rootRelative = _rootRelative(eventPath);
    final String? summaryPath = summaryPathFor(rootRelative);
    if (summaryPath == null) return null;

    return <String, Object?>{
      rootRelative: eventPayload,
      summaryPath: newSummaryFor(eventPayload),
    };
  }

  /// A path with no leading slash, as the keys of a root update must be.
  static String _rootRelative(String path) {
    return path.startsWith('/') ? path.substring(1) : path;
  }

  /// Removes the summary of an event that has been deleted.
  static Future<void> removeSummary(DatabaseReference eventRef) async {
    final DatabaseReference? summaryRef = summaryRefFor(eventRef);
    if (summaryRef == null) return;

    try {
      await summaryRef.remove();
    } catch (error) {
      if (kDebugMode) {
        debugPrint('Could not remove event summary: $error');
      }
    }
  }
}
