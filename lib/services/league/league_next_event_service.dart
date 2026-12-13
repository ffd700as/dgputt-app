import 'package:dgputt/models/single_event_models.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';

/// Keeps `_leaguesData/{leagueId}/nextEvent` pointing at the league's current
/// event: its soonest upcoming one, or, when it has none, the last one it
/// held.
///
/// Holding the last event is what lets a league be told apart from an
/// abandoned one without reading its events. A league between seasons has no
/// upcoming event, and by its date alone the search page can still see it ran
/// something three weeks ago. The alternative was a second cached field for
/// the last event, which would carry the same payload for the same league and
/// have to be kept in step with this one.
///
/// The name stays `nextEvent` because that is what it holds whenever there is
/// one, and renaming the key would strand every record already written.
/// Callers that mean strictly upcoming, such as the leagues page's Upcoming
/// section, filter on [isUpcoming]; the cache never does that filtering for
/// them.
///
/// The payload uses the exact same fields as an entry in `_singleEventsData`
/// (see [SingleEventInstance.toDataJson]) plus the event `id`, so the leagues
/// page can render upcoming events from followed leagues without reading
/// `_leagues/{leagueId}/events`.
class LeagueNextEventService {
  /// Child key under `_leaguesData/{leagueId}` holding the cached event.
  static const String nextEventKey = 'nextEvent';

  /// Child key holding the day [refreshNextEvent] last checked the cache
  /// against the league's events.
  ///
  /// Beside the record rather than inside it, so `nextEvent` stays exactly the
  /// `_singleEventsData` shape that reads it.
  static const String nextEventCheckedAtKey = 'nextEventCheckedAt';

  /// How many summaries whose event is gone [refreshNextEvent] will step over
  /// before giving up on the summaries and scanning the events instead.
  ///
  /// One read each, so this is the difference between a handful of small
  /// reads and one per orphan on a league whose summaries have gone badly out
  /// of step.
  static const int _maxOrphanedCandidates = 5;

  final DatabaseReference leaguesRef = FirebaseDatabase.instance.ref(
    '_leagues',
  );
  final DatabaseReference leaguesDataRef = FirebaseDatabase.instance.ref(
    '_leaguesData',
  );
  final DatabaseReference leagueEventsDataRef = FirebaseDatabase.instance.ref(
    '_leagueEventsData',
  );

  /// Builds the `nextEvent` payload from a raw `_leagues/../events/..` event.
  ///
  /// Mirrors the `_singleEventsData` shape so both sources can be read with
  /// [SingleEventInstance.fromJson].
  static Map<String, dynamic> buildNextEventData({
    required String eventId,
    required Map<String, dynamic> eventPayload,
  }) {
    final int playerCount =
        (eventPayload['playerCount'] as num?)?.toInt() ??
        playerCountFromEventNode(eventPayload);
    final SingleEventInstance event = SingleEventInstance.fromJson({
      ...eventPayload,
      'id': eventId,
      'playerCount': playerCount,
    });
    return <String, dynamic>{
      'id': eventId,
      ...event.toDataJson(),
      // Not part of the `_singleEventsData` shape, but the leagues page needs
      // them to pick the row's shortcut action without loading the event.
      'checkIn': event.checkIn ?? false,
      'checkInMode': event.resolvedCheckInMode.name,
      'registration': event.registration ?? false,
    };
  }

  /// Whether a league's cached event needs recomputing from its events.
  ///
  /// The cache is written forward, when an event is created or edited, and
  /// nothing runs when a day rolls over. So a league whose cached event was
  /// yesterday keeps pointing at yesterday, the Upcoming section filters it
  /// out, and the round next week never appears. That is what this catches on
  /// the next load.
  ///
  /// Not more than once a day per league. A league with nothing else
  /// scheduled recomputes to the same past event every time, and without the
  /// day stamp that is a read on every app start, forever. Once a day is
  /// enough, because a new event writes the cache itself as it is created.
  static bool needsRecompute({
    required DateTime? cachedDate,
    required DateTime? checkedAt,
    required DateTime now,
  }) {
    if (cachedDate == null) return false;
    if (isUpcoming(cachedDate, now)) return false;
    if (checkedAt == null) return true;
    return !_isSameDay(checkedAt, now);
  }

  static bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  /// An event counts as upcoming until the end of the day it is held on, so
  /// an event earlier today still shows up for the rest of that day.
  ///
  /// The leagues page filters with the same rule, so what is cached and what
  /// is displayed always agree.
  static bool isUpcoming(DateTime date, DateTime now) {
    return !date.isBefore(DateTime(now.year, now.month, now.day));
  }

  /// Registered players on a raw `_leagues/{id}/events/{id}` event node.
  ///
  /// Always derive the count from the event node rather than from a `.get()`
  /// on its `_players` child: with the event listener attached, that child
  /// read can come back holding the event node itself, which counted the
  /// event's own fields as players.
  static int playerCountFromEventNode(Object? eventValue) {
    if (eventValue is! Map) return 0;
    final Object? players = eventValue['_players'];
    return players is Map ? players.length : 0;
  }

  /// The player record for [uid] from a snapshot that should hold
  /// `_players/{uid}`.
  ///
  /// Tolerates a snapshot that came back holding the event node instead: a
  /// `.get()` below a node with an attached listener can return the listened
  /// node, which otherwise reads as "not registered".
  static Map<dynamic, dynamic>? playerRecordFromSnapshot(
    Object? value,
    String uid,
  ) {
    if (value is! Map) return null;
    if (value['uid'] == uid) return value;

    final Object? players = value['_players'];
    if (players is Map) {
      final Object? record = players[uid];
      if (record is Map && record['uid'] == uid) return record;
    }
    return null;
  }

  /// Decides whether [candidateDate] should replace the currently stored
  /// [stored] payload.
  ///
  /// An upcoming event always beats a past one, and among two upcoming events
  /// the sooner wins. Among two past events the later wins, so a league with
  /// nothing scheduled keeps pointing at the last thing it actually held
  /// rather than at its first ever event. The same event replacing itself is
  /// a refresh and always goes through.
  /// Whether [stored] holds an event that has already passed, so it cannot be
  /// compared against to find the soonest one.
  static bool isCachePast({
    required Map<String, dynamic>? stored,
    required DateTime now,
  }) {
    if (stored == null) return false;
    final DateTime? storedDate = DateTime.tryParse(
      stored['date']?.toString() ?? '',
    );
    return storedDate != null && !isUpcoming(storedDate, now);
  }

  static bool shouldReplaceNextEvent({
    required Map<String, dynamic>? stored,
    required String candidateId,
    required DateTime candidateDate,
    required DateTime now,
  }) {
    if (stored == null) return true;
    if (stored['id']?.toString() == candidateId) return true;

    final DateTime? storedDate = DateTime.tryParse(
      stored['date']?.toString() ?? '',
    );
    if (storedDate == null) return true;

    final bool candidateUpcoming = isUpcoming(candidateDate, now);
    final bool storedUpcoming = isUpcoming(storedDate, now);

    if (candidateUpcoming != storedUpcoming) return candidateUpcoming;

    // Both ahead: the sooner one is next. Both behind: the later one is the
    // most recent sign of life.
    return candidateUpcoming
        ? candidateDate.isBefore(storedDate)
        : candidateDate.isAfter(storedDate);
  }

  DatabaseReference _nextEventRef(String leagueId) =>
      leaguesDataRef.child(leagueId).child(nextEventKey);

  /// Traces every decision, so a cache that does not move can be told apart
  /// from one that was never asked to.
  static void _log(String message) => debugPrint('[nextEvent] $message');

  /// Stores a newly created league event as `nextEvent` when it wins against
  /// whatever is already cached, by the rules in [shouldReplaceNextEvent].
  ///
  /// A back-dated event counts too: it replaces a cached past event it is
  /// more recent than, so adding a missed round moves the league's last sign
  /// of life forward. It never displaces an event that is still to come.
  ///
  /// [eventPayload] is the same map written to
  /// `_leagues/{leagueId}/events/{eventId}`.
  Future<void> updateNextEventOnCreate({
    required String leagueId,
    required String eventId,
    required Map<String, dynamic> eventPayload,
  }) async {
    final DateTime? candidateDate = DateTime.tryParse(
      eventPayload['date']?.toString() ?? '',
    );
    if (candidateDate == null) {
      _log('league $leagueId: event $eventId has no usable date, skipped');
      return;
    }

    final DatabaseReference nextEventRef = _nextEventRef(leagueId);
    final DataSnapshot snapshot = await nextEventRef.get();
    final Map<String, dynamic>? stored = snapshot.value is Map
        ? Map<String, dynamic>.from(snapshot.value as Map)
        : null;

    final DateTime now = DateTime.now();

    // A cache that has gone past says nothing about what is soonest, so any
    // upcoming candidate would beat it even with a sooner event already in the
    // league. Pick from the league's events instead.
    if (isCachePast(stored: stored, now: now)) {
      _log('league $leagueId: cache is past, re-picking from all events');
      await refreshNextEvent(leagueId);
      return;
    }

    if (!shouldReplaceNextEvent(
      stored: stored,
      candidateId: eventId,
      candidateDate: candidateDate,
      now: now,
    )) {
      _log(
        'league $leagueId: kept ${stored?['id']} (${stored?['date']}), '
        'new event $eventId ($candidateDate) does not win',
      );
      return;
    }

    await nextEventRef.set(
      buildNextEventData(eventId: eventId, eventPayload: eventPayload),
    );
    _log('league $leagueId: set to new event $eventId ($candidateDate)');
  }

  /// The id of the soonest event that has not passed, from a map of event
  /// summaries keyed by id, or null when none qualifies.
  ///
  /// Finished events still count for the rest of their day, matching
  /// [isUpcoming], so the leagues page can report Finished rather than
  /// silently jumping to the following event. A finished event dated beyond
  /// today is not that case, though - it is a data error (an event closed out
  /// while its date was left in the future) and must not get stuck as the
  /// league's next event forever, so it is skipped here.
  ///
  /// Pure, so which event wins is testable without a database. Ties go to
  /// whichever was seen first, which only arises for two events at the same
  /// instant.
  static String? pickNextEventId(
    Map<dynamic, dynamic> summariesById,
    DateTime now,
  ) {
    DateTime? bestDate;
    String? bestId;
    final DateTime today = DateTime(now.year, now.month, now.day);

    summariesById.forEach((key, value) {
      if (value is! Map) return;
      final DateTime? date = DateTime.tryParse(value['date']?.toString() ?? '');
      if (date == null || !isUpcoming(date, now)) return;
      final DateTime dateDay = DateTime(date.year, date.month, date.day);
      if (value['finished'] == true && dateDay.isAfter(today)) return;
      if (bestDate != null && !date.isBefore(bestDate!)) return;
      bestDate = date;
      bestId = key.toString();
    });

    return bestId;
  }

  /// The id of the event the cache should point at: the soonest upcoming one,
  /// or the most recent past one when the league has nothing scheduled.
  ///
  /// Null only when the league has no event with a usable date at all, which
  /// is the one case where the cache is cleared.
  static String? pickCachedEventId(
    Map<dynamic, dynamic> summariesById,
    DateTime now,
  ) {
    final String? upcoming = pickNextEventId(summariesById, now);
    if (upcoming != null) return upcoming;

    DateTime? latestDate;
    String? latestId;

    summariesById.forEach((key, value) {
      if (value is! Map) return;
      final DateTime? date = DateTime.tryParse(value['date']?.toString() ?? '');
      if (date == null) return;
      if (latestDate != null && !date.isAfter(latestDate!)) return;
      latestDate = date;
      latestId = key.toString();
    });

    return latestId;
  }

  /// Recomputes `nextEvent` for a league, and clears it when the league has
  /// no events at all.
  ///
  /// Which event is next is decided from the league's event summaries, which
  /// is about 9KB for the busiest league here. Reading the events to compare
  /// their dates meant downloading every roster, match and score the league
  /// had ever recorded: 740KB, to pick one date out of twenty-six.
  ///
  /// The winner is then read on its own, because the cached record carries
  /// `checkIn` and `registration` for the leagues page's shortcut button and
  /// a summary does not. One event rather than all of them.
  ///
  /// A summary whose event is gone is skipped and the next candidate tried.
  /// `tool/build_league_event_summaries.js` leaves orphaned summaries in place
  /// by design, so one stale record must not be able to clear a league's
  /// cache while it still has real events. Bounded by
  /// [_maxOrphanedCandidates], so a badly broken league costs a few small
  /// reads and then the scan, rather than one read per orphan.
  ///
  /// Falls back to scanning the events when the summaries answer nothing: a
  /// league that has none, or one whose every candidate turned out to be an
  /// orphan. Either way the scan is the only thing left that can answer, and
  /// a league must not quietly lose its cached event to a bookkeeping gap.
  Future<void> refreshNextEvent(String leagueId) async {
    final DatabaseReference eventsRef = leaguesRef
        .child(leagueId)
        .child('events');

    final DataSnapshot summaries = await leagueEventsDataRef
        .child(leagueId)
        .get();

    String? bestEventId;
    Map<String, dynamic>? bestEvent;

    if (summaries.value is Map) {
      final Map<dynamic, dynamic> candidates = Map<dynamic, dynamic>.from(
        summaries.value as Map,
      );

      for (int attempt = 0; attempt < _maxOrphanedCandidates; attempt++) {
        final String? candidateId = pickCachedEventId(
          candidates,
          DateTime.now(),
        );
        if (candidateId == null) break;

        final DataSnapshot eventSnap = await eventsRef.child(candidateId).get();
        if (eventSnap.value is Map) {
          bestEventId = candidateId;
          bestEvent = Map<String, dynamic>.from(eventSnap.value as Map);
          break;
        }

        _log(
          'league $leagueId: summary $candidateId has no event left, '
          'trying the next one',
        );
        candidates.remove(candidateId);
      }
    }

    if (bestEvent == null) {
      // Either the league has no summaries, in which case this reads nothing
      // for a league with no events, or every candidate was an orphan.
      final DataSnapshot snapshot = await eventsRef.get();
      if (snapshot.value is Map) {
        final Map<dynamic, dynamic> raw =
            snapshot.value as Map<dynamic, dynamic>;
        bestEventId = pickCachedEventId(raw, DateTime.now());
        if (bestEventId != null && raw[bestEventId] is Map) {
          bestEvent = Map<String, dynamic>.from(raw[bestEventId] as Map);
        }
      }
    }

    // The record and the day it was worked out, together, so a cache that
    // holds a past event because that is the truth can be told apart from one
    // that holds a past event because nobody has looked since.
    final DatabaseReference leagueDataRef = leaguesDataRef.child(leagueId);
    final String today = _dayStamp(DateTime.now());

    if (bestEvent == null || bestEventId == null) {
      await leagueDataRef.update(<String, Object?>{
        nextEventKey: null,
        nextEventCheckedAtKey: today,
      });
      _log('league $leagueId: no event with a usable date, cleared');
      return;
    }

    await leagueDataRef.update(<String, Object?>{
      nextEventKey: buildNextEventData(
        eventId: bestEventId,
        eventPayload: bestEvent,
      ),
      nextEventCheckedAtKey: today,
    });
    _log('league $leagueId: refreshed to $bestEventId');
  }

  /// A date as `yyyy-mm-dd`, which is all [needsRecompute] compares.
  static String _dayStamp(DateTime date) {
    final String month = date.month.toString().padLeft(2, '0');
    final String day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  /// Updates just `playerCount` on the cached event, and only when the cache
  /// is pointing at [eventId].
  ///
  /// [resolveCount] is called only after that check passes, so registrations
  /// in events that are not a league's next event cost one small read.
  /// Best-effort: never throws, since it runs behind a registration.
  Future<void> trySyncPlayerCount({
    required String? leagueId,
    required String? eventId,
    required Future<int> Function() resolveCount,
  }) async {
    if (leagueId == null || leagueId.isEmpty) return;
    if (eventId == null || eventId.isEmpty) return;

    try {
      final DatabaseReference nextEventRef = _nextEventRef(leagueId);
      final DataSnapshot idSnapshot = await nextEventRef.child('id').get();
      if (idSnapshot.value?.toString() != eventId) return;

      final int playerCount = await resolveCount();
      await nextEventRef.child('playerCount').set(playerCount);
      _log('league $leagueId: $eventId playerCount set to $playerCount');
    } catch (error) {
      _log('league $leagueId: playerCount sync FAILED: $error');
    }
  }

  /// Mirrors an event's started/finished flags onto the cached event, when
  /// the cache is pointing at [eventId].
  ///
  /// Patches the flags rather than recomputing which event is next, so a
  /// finished event keeps its place on the leagues page for the rest of its
  /// day instead of being replaced the moment it ends.
  /// Best-effort: never throws, since it runs behind a start or finish.
  Future<void> trySyncEventState({
    required String? leagueId,
    required String? eventId,
    bool? started,
    bool? finished,
  }) async {
    if (leagueId == null || leagueId.isEmpty) return;
    if (eventId == null || eventId.isEmpty) return;
    if (started == null && finished == null) return;

    try {
      final DatabaseReference nextEventRef = _nextEventRef(leagueId);
      final DataSnapshot idSnapshot = await nextEventRef.child('id').get();
      if (idSnapshot.value?.toString() != eventId) return;

      await nextEventRef.update(<String, Object?>{
        if (started != null) 'started': started,
        if (finished != null) 'finished': finished,
      });
      _log(
        'league $leagueId: $eventId state started=$started finished=$finished',
      );
    } catch (error) {
      _log('league $leagueId: state sync FAILED: $error');
    }
  }

  /// Best-effort [refreshNextEvent] for flows where a stale cache must never
  /// break the edit or delete the user asked for.
  Future<void> tryRefreshNextEvent(String? leagueId) async {
    if (leagueId == null || leagueId.isEmpty) {
      _log('refresh skipped: no active league id');
      return;
    }
    try {
      await refreshNextEvent(leagueId);
    } catch (error) {
      _log('league $leagueId: refresh FAILED: $error');
    }
  }

  /// Best-effort wrapper used from UI flows where a failed cache update must
  /// never break event creation.
  Future<void> tryUpdateNextEventOnCreate({
    required String leagueId,
    required String eventId,
    required Map<String, dynamic> eventPayload,
  }) async {
    try {
      await updateNextEventOnCreate(
        leagueId: leagueId,
        eventId: eventId,
        eventPayload: eventPayload,
      );
    } catch (error) {
      _log('league $leagueId: update on create FAILED: $error');
    }
  }
}
