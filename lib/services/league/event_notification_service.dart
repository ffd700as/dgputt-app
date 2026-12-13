import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// Push notifications an admin's actions in an event send to its players.
///
/// Delivery runs in Cloud Functions, which check that the caller administers
/// the event. Everything here is best effort: a notification that fails must
/// never undo or block the action that triggered it.
class EventNotificationService {
  const EventNotificationService._();

  static const Duration _timeout = Duration(seconds: 20);

  /// Tells [playerUid] that an admin added them to the event.
  ///
  /// Skipped when the signed-in user added themselves. Never throws.
  static Future<void> notifyPlayerAdded({
    required String? leagueId,
    required String? eventId,
    required String playerUid,
  }) async {
    if (leagueId == null || leagueId.isEmpty) return;
    if (eventId == null || eventId.isEmpty) return;
    if (playerUid.isEmpty) return;
    if (FirebaseAuth.instance.currentUser?.uid == playerUid) return;

    try {
      await FirebaseFunctions.instance
          .httpsCallable('sendPlayerAddedNotification')
          .call(<String, dynamic>{
            'leagueId': leagueId,
            'eventId': eventId,
            'playerUid': playerUid,
          })
          .timeout(_timeout);
    } catch (error) {
      debugPrint('sendPlayerAddedNotification failed: $error');
    }
  }
}
