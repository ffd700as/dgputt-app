import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';

/// Outcome of checking a PIN with [EventPinService.verify].
enum PinCheckResult { correct, wrong, tooManyAttempts, failed }

/// Where a league or standalone event keeps its PIN.
///
/// League events use the league's PIN. Standalone events (the placeholder
/// league [standaloneLeagueId]) use their own.
@immutable
class PinScope {
  const PinScope._(this.kind, this.id);

  /// League events: the league's PIN.
  const PinScope.league(String leagueId) : this._('leagues', leagueId);

  /// Standalone events: the event's own PIN.
  const PinScope.singleEvent(String eventId) : this._('single_events', eventId);

  final String kind;
  final String id;

  static const String standaloneLeagueId = '__single_events__';

  /// The scope for an event reference: `_leagues/{leagueId}/events/{eventId}`
  /// or `_single_events/{eventId}`.
  static PinScope? fromEventRef(DatabaseReference eventRef) {
    final List<String> parts = eventRef.path
        .split('/')
        .where((String p) => p.isNotEmpty)
        .toList();
    if (parts.length >= 2 && parts[0] == '_single_events') {
      return PinScope.singleEvent(parts[1]);
    }
    if (parts.length >= 2 && parts[0] == '_leagues') {
      return PinScope.league(parts[1]);
    }
    return null;
  }

  /// The ids the verifyEventPin function expects.
  ({String leagueId, String eventId}) callArgs(String eventId) =>
      kind == 'single_events'
      ? (leagueId: standaloneLeagueId, eventId: id)
      : (leagueId: id, eventId: eventId);
}

/// PINs for registering to league and standalone events.
///
/// The PIN is checked by the verifyEventPin function, so players never read
/// it. Admins keep it in `/_pinSecrets/{kind}/{id}`, which only they can read.
/// Until older app versions are gone, the PIN is also written to the league
/// or event itself, where those versions read it.
class EventPinService {
  const EventPinService();

  DatabaseReference _secretRef(PinScope scope) =>
      FirebaseDatabase.instance.ref('_pinSecrets/${scope.kind}/${scope.id}');

  /// Checks [pin] for registering to the event at [eventRef].
  Future<PinCheckResult> verify({
    required DatabaseReference eventRef,
    required String pin,
  }) async {
    final PinScope? scope = PinScope.fromEventRef(eventRef);
    final String? eventId = eventRef.key;
    if (scope == null || eventId == null) return PinCheckResult.failed;
    final ({String leagueId, String eventId}) args = scope.callArgs(eventId);
    try {
      final HttpsCallableResult<dynamic> result = await FirebaseFunctions
          .instance
          .httpsCallable('verifyEventPin')
          .call(<String, String>{
            'leagueId': args.leagueId,
            'eventId': args.eventId,
            'pin': pin,
          });
      final Object? data = result.data;
      return data is Map && data['ok'] == true
          ? PinCheckResult.correct
          : PinCheckResult.wrong;
    } on FirebaseFunctionsException catch (e) {
      debugPrint('verifyEventPin failed: ${e.code} ${e.message}');
      return e.code == 'resource-exhausted'
          ? PinCheckResult.tooManyAttempts
          : PinCheckResult.failed;
    } catch (e) {
      debugPrint('verifyEventPin failed: $e');
      return PinCheckResult.failed;
    }
  }

  /// The PIN for admins to see and edit. Falls back to [publicPin], the copy
  /// on the league or event, for PINs set before `/_pinSecrets` existed.
  Future<String> readForAdmin(PinScope scope, {String? publicPin}) async {
    try {
      final DataSnapshot snapshot = await _secretRef(scope).get();
      final Object? value = snapshot.value;
      if (value is String) return value;
    } catch (e) {
      debugPrint('Reading PIN for ${scope.kind}/${scope.id} failed: $e');
    }
    return publicPin ?? '';
  }

  /// Saves the PIN where admins read it. The caller still writes the public
  /// copy on the league or event (for older app versions), so a failure here
  /// is logged and does not stop the save.
  Future<void> save(PinScope scope, String pin) async {
    final String trimmed = pin.trim();
    try {
      if (trimmed.isEmpty) {
        await _secretRef(scope).remove();
      } else {
        await _secretRef(scope).set(trimmed);
      }
    } catch (e) {
      debugPrint('Saving PIN for ${scope.kind}/${scope.id} failed: $e');
    }
  }
}
