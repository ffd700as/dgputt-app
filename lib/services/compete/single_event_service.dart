import 'package:dgputt/models/single_event_models.dart';
import 'package:dgputt/utils/single_event_permissions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';

class SingleEventService {
  final DatabaseReference singleEventsRef = FirebaseDatabase.instance.ref(
    '_single_events',
  );
  final DatabaseReference singleEventsDataRef = FirebaseDatabase.instance.ref(
    '_singleEventsData',
  );

  /// Every event the directory can show, built from the summaries alone.
  ///
  /// This used to download `_single_events` as well and merge the two, with
  /// the summary winning, so the full events only ever contributed fields a
  /// summary happened to be missing. That cost every roster, match tree and
  /// message thread of every event ever held, on each visit, to draw a list of
  /// titles and dates.
  ///
  /// An event with no summary is therefore not listed. `tool/
  /// fix_event_summaries.js` reports any such event and fills the gap.
  ///
  /// The summary holds what a row draws and no more. Anything else an event
  /// needs is read when it is opened, see `openSingleEvent`.
  Future<List<SingleEventInstance>> fetchAndReturnEvents() async {
    final DataSnapshot snapshot = await singleEventsDataRef.get();
    if (snapshot.value is! Map) {
      return const <SingleEventInstance>[];
    }
    final Map<dynamic, dynamic> eventDataById =
        snapshot.value as Map<dynamic, dynamic>;

    final List<SingleEventInstance> events = <SingleEventInstance>[];
    for (final MapEntry<dynamic, dynamic> entry in eventDataById.entries) {
      final dynamic rawEventData = entry.value;
      if (rawEventData is! Map) {
        continue;
      }

      final String eventId = entry.key.toString();
      try {
        final Map<String, dynamic> eventData = <String, dynamic>{
          ...Map<String, dynamic>.from(rawEventData),
          'id': eventId,
        };
        if (eventData['archived'] == true) {
          continue;
        }
        events.add(SingleEventInstance.fromJson(eventData));
      } catch (error) {
        if (kDebugMode) {
          debugPrint('Error parsing single event $eventId: $error');
        }
      }
    }
    return events;
  }

  /// The few fields an event needs on open that its summary does not carry.
  ///
  /// Admin rights and the PIN gate live on the event itself. Read narrowly and
  /// in parallel, so opening one event costs three small reads rather than the
  /// whole directory costing every event's full record.
  Future<({List<String>? admins, bool usePin, String pin})> fetchEventAccess(
    String eventId,
  ) async {
    final DatabaseReference eventRef = singleEventsRef.child(eventId);
    final List<DataSnapshot> snapshots =
        await Future.wait<DataSnapshot>(<Future<DataSnapshot>>[
          eventRef.child('admins').get(),
          eventRef.child('usePin').get(),
          eventRef.child('pin').get(),
        ]);

    final dynamic rawAdmins = snapshots[0].value;
    return (
      admins: rawAdmins is List
          ? rawAdmins.whereType<String>().toList()
          : rawAdmins is Map
          ? rawAdmins.values.whereType<String>().toList()
          : null,
      usePin: snapshots[1].value == true,
      pin: snapshots[2].value?.toString() ?? '',
    );
  }

  /// The events the signed-in player follows.
  ///
  /// Read from `_users/{uid}/favouriteSingleEvents` alone. The inverted index
  /// at `_singleEventFavorites` holds the same answer for every player at
  /// once, so reading it here downloaded the whole cross-user index to learn
  /// one player's follows. It is still written by [starEvent] / [unstarEvent],
  /// as the counterpart of `_leagueFavorites`, which event notifications will
  /// need to find a given event's followers server-side.
  Future<List<String>> fetchAndReturnFavouriteEventIds() async {
    final User? currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      return const <String>[];
    }

    final DatabaseReference userFavouritesRef = FirebaseDatabase.instance
        .ref('_users')
        .child(currentUser.uid)
        .child('favouriteSingleEvents');
    final DataSnapshot userSnapshot = await userFavouritesRef.get();
    if (userSnapshot.value is! Map) {
      return <String>[];
    }

    final Map<dynamic, dynamic> favouriteMap =
        userSnapshot.value as Map<dynamic, dynamic>;
    return <String>[for (final key in favouriteMap.keys) key.toString()];
  }

  Future<String> createSingleEvent(SingleEventInstance newEvent) async {
    final String eventId = singleEventsRef.push().key!;
    newEvent.id = eventId;
    await _persistSingleEvent(
      eventId: eventId,
      eventPayload: newEvent.toJson(),
    );
    return eventId;
  }

  Future<String> createSingleEventFromPayload(
    Map<String, dynamic> eventPayload,
  ) async {
    final String eventId = singleEventsRef.push().key!;
    await _persistSingleEvent(eventId: eventId, eventPayload: eventPayload);
    return eventId;
  }

  Future<void> starEvent(String eventId) async {
    final User? currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      throw StateError('User must be signed in to star events.');
    }
    final String userId = currentUser.uid;
    final DatabaseReference userRef = FirebaseDatabase.instance
        .ref('_users')
        .child(userId);
    await userRef.child('favouriteSingleEvents').child(eventId).set(true);
    await FirebaseDatabase.instance
        .ref('_singleEventFavorites')
        .child(eventId)
        .child(userId)
        .set(true);
  }

  Future<void> unstarEvent(String eventId) async {
    final User? currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      throw StateError('User must be signed in to unstar events.');
    }
    final String userId = currentUser.uid;
    final DatabaseReference userRef = FirebaseDatabase.instance
        .ref('_users')
        .child(userId);
    await userRef.child('favouriteSingleEvents').child(eventId).remove();
    await FirebaseDatabase.instance
        .ref('_singleEventFavorites')
        .child(eventId)
        .child(userId)
        .remove();
  }

  Future<void> updateFeatured(SingleEventInstance event) async {
    final String? userId = FirebaseAuth.instance.currentUser?.uid;
    if (!canManageSingleEventFeatured(userId)) {
      throw StateError('Only super admins can feature single events.');
    }
    final bool featured = event.isFeatured == true;
    await FirebaseDatabase.instance.ref().update(<String, Object?>{
      '_single_events/${event.id}/isFeatured': featured,
      '_singleEventsData/${event.id}/isFeatured': featured,
    });
  }

  Future<void> _persistSingleEvent({
    required String eventId,
    required Map<String, dynamic> eventPayload,
  }) async {
    final Map<String, dynamic> persistedEvent = Map<String, dynamic>.from(
      eventPayload,
    );
    persistedEvent['id'] = eventId;
    final SingleEventInstance singleEvent = SingleEventInstance.fromJson({
      ...persistedEvent,
      'playerCount': (persistedEvent['playerCount'] as num?)?.toInt() ?? 0,
    });
    await FirebaseDatabase.instance.ref().update(<String, Object?>{
      '_single_events/$eventId': persistedEvent,
      '_singleEventsData/$eventId': singleEvent.toDataJson(),
    });
  }
}
