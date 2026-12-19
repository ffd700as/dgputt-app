import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'notification_token_repository.dart';

/// Firestore implementation of [NotificationTokenRepository].
///
/// Storage, as read by `functions/helpers/push.js`:
/// ```
/// /fcm_tokens/{fid}
///   - type: "fid"
///   - fid: string
///   - userId: string
///   - platform: string (ios/android)
///   - createdAt: timestamp
///   - updatedAt: timestamp
///
/// /users/{userId}/fcm_tokens/{fid}
///   - (same fields)
/// ```
///
/// Older app versions wrote `{ token, userId, platform, ... }` (no `type`)
/// under the token as doc id. Those docs are only deleted here.
class FirestoreTokenRepository implements NotificationTokenRepository {
  final FirebaseFirestore _firestore;

  /// Collection name for global token storage
  final String _tokensCollection;

  FirestoreTokenRepository({
    FirebaseFirestore? firestore,
    this._tokensCollection = 'fcm_tokens',
  }) : _firestore = firestore ?? FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _globalDoc(String id) =>
      _firestore.collection(_tokensCollection).doc(id);

  DocumentReference<Map<String, dynamic>> _userDoc(String userId, String id) =>
      _firestore
          .collection('users')
          .doc(userId)
          .collection('fcm_tokens')
          .doc(id);

  @override
  Future<void> saveFid({required String fid, required String userId}) async {
    final now = FieldValue.serverTimestamp();
    final data = {
      'type': 'fid',
      'fid': fid,
      'userId': userId,
      'platform': DeviceInfo.current().platform,
      'createdAt': now,
      'updatedAt': now,
    };

    try {
      final batch = _firestore.batch()
        ..set(_globalDoc(fid), data, SetOptions(merge: true))
        ..set(_userDoc(userId, fid), data, SetOptions(merge: true));
      await batch.commit();

      if (kDebugMode) {
        debugPrint('📬 FirestoreTokenRepository: FID saved for user: $userId');
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('🔴 FirestoreTokenRepository: Error saving FID: $e');
      }
      rethrow;
    }
  }

  @override
  Future<void> deleteFid({required String fid, required String userId}) =>
      _deleteBoth(id: fid, userId: userId, what: 'FID');

  @override
  Future<void> deleteLegacyToken({
    required String token,
    required String userId,
  }) => _deleteBoth(id: token, userId: userId, what: 'legacy token');

  /// Deletes one id from both collections, each on its own: the rules refuse
  /// deleting a global doc that is missing or belongs to another user, and
  /// that must not stop the user's own doc from going.
  Future<void> _deleteBoth({
    required String id,
    required String userId,
    required String what,
  }) async {
    for (final ref in [_userDoc(userId, id), _globalDoc(id)]) {
      try {
        await ref.delete();
      } catch (e) {
        if (kDebugMode) {
          debugPrint(
            '🔴 FirestoreTokenRepository: Could not delete $what at ${ref.path}: $e',
          );
        }
      }
    }

    if (kDebugMode) {
      debugPrint('📬 FirestoreTokenRepository: Deleted $what docs');
    }
  }
}
