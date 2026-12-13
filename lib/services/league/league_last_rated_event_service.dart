import 'package:dgputt/models/league_event_enums.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';

/// The most recently rated event of a league, as cached on the league.
class LastRatedEvent {
  const LastRatedEvent({
    required this.leagueId,
    required this.eventId,
    required this.title,
    this.finishedAt,
  });

  final String leagueId;
  final String eventId;
  final String title;
  final DateTime? finishedAt;

  static LastRatedEvent? fromJson(String leagueId, Object? value) {
    if (value is! Map) return null;
    final Map<dynamic, dynamic> raw = Map<dynamic, dynamic>.from(value);
    final String eventId = (raw['id'] ?? '').toString();
    if (eventId.isEmpty) return null;
    final int? at = (raw['finishedAt'] as num?)?.toInt();
    return LastRatedEvent(
      leagueId: leagueId,
      eventId: eventId,
      title: (raw['title'] ?? 'Event').toString(),
      finishedAt: at == null ? null : DateTime.fromMillisecondsSinceEpoch(at),
    );
  }
}

/// Keeps `_leaguesData/{leagueId}/lastRatedEvent` pointing at the league's
/// most recently rated event.
///
/// Sibling of `nextEvent`, and there for the same reason: a player has no
/// index from themselves to their events, so without a small cached pointer
/// per league the only way to find a result card would be to load every event
/// of every followed league.
class LeagueLastRatedEventService {
  LeagueLastRatedEventService();

  /// Whether finishing an event should point its league at it.
  ///
  /// Field events answer through their rating run: it rates on finish, so
  /// whether anything was rated is known by the time this is asked. Cornhole
  /// rates each match as its round is saved, so its finish has no run to ask
  /// and would never publish a pointer - which left cornhole players without
  /// the result card the builder has always been able to draw for them.
  ///
  /// Cornhole therefore qualifies on the same terms its rating does: the
  /// toggle on, singles (team matches are never rated), and scores actually on
  /// the board. An unrated event still publishes nothing.
  static bool shouldPublishOnFinish({
    required bool fieldRoundsRated,
    required EventFormat? format,
    required PlayerMode? playerMode,
    required bool ratingEnabled,
    required bool hasPlayedMatches,
  }) {
    if (fieldRoundsRated) return true;
    if (format != EventFormat.cornhole) return false;
    if (!ratingEnabled) return false;
    if (playerMode != PlayerMode.singles) return false;
    return hasPlayedMatches;
  }

  /// Child key under `_leaguesData/{leagueId}` holding the cached event.
  static const String lastRatedEventKey = 'lastRatedEvent';

  final DatabaseReference leaguesDataRef = FirebaseDatabase.instance.ref(
    '_leaguesData',
  );

  DatabaseReference _ref(String leagueId) =>
      leaguesDataRef.child(leagueId).child(lastRatedEventKey);

  /// Point the league at [eventId]. Best-effort: a failed cache write must
  /// never break the finish the TD asked for.
  Future<void> trySet({
    required String? leagueId,
    required String? eventId,
    required String title,
  }) async {
    if (leagueId == null || leagueId.isEmpty) return;
    if (eventId == null || eventId.isEmpty) return;
    try {
      await _ref(leagueId).set(<String, Object?>{
        'id': eventId,
        'title': title,
        'finishedAt': ServerValue.timestamp,
      });
      _log('league $leagueId: last rated event $eventId');
    } catch (error) {
      _log('league $leagueId: last rated event write FAILED: $error');
    }
  }

  /// Read a league's cached pointer, or null when it has none.
  Future<LastRatedEvent?> tryRead(String leagueId) async {
    if (leagueId.isEmpty) return null;
    try {
      final DataSnapshot snapshot = await _ref(leagueId).get();
      return LastRatedEvent.fromJson(leagueId, snapshot.value);
    } catch (error) {
      _log('league $leagueId: last rated event read FAILED: $error');
      return null;
    }
  }

  static void _log(String message) => debugPrint('[lastRatedEvent] $message');
}
