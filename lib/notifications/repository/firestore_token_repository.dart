import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'notification_token_repository.dart';

/// Firestore implementation of [NotificationTokenRepository].
///
/// Token storage structure:
/// ```
/// /fcm_tokens/{token}
///   - token: string
///   - userId: string? (null if device-level)
///   - platform: string (ios/android)
///   - createdAt: timestamp
///   - updatedAt: timestamp
///
/// /users/{userId}/fcm_tokens/{token}
///   - (same structure, for user-specific queries)
/// ```
class FirestoreTokenRepository implements NotificationTokenRepository {
  final FirebaseFirestore _firestore;

  /// Collection name for global token storage
  final String _tokensCollection;

  FirestoreTokenRepository({
    FirebaseFirestore? firestore,
    String tokensCollection = 'fcm_tokens',
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _tokensCollection = tokensCollection;

  @override
  Future<void> saveToken({required String token, String? userId}) async {
    try {
      final deviceInfo = DeviceInfo.current();
      final now = FieldValue.serverTimestamp();

      final tokenData = {
        'token': token,
        'userId': userId,
        'platform': deviceInfo.platform,
        'updatedAt': now,
      };

      // Save to global tokens collection
      await _firestore.collection(_tokensCollection).doc(token).set({
        ...tokenData,
        'createdAt': now,
      }, SetOptions(merge: true));

      // If user is logged in, also save under user's subcollection
      if (userId != null && userId.isNotEmpty) {
        await _firestore
            .collection('users')
            .doc(userId)
            .collection('fcm_tokens')
            .doc(token)
            .set({...tokenData, 'createdAt': now}, SetOptions(merge: true));
      }

      if (kDebugMode) {
        debugPrint(
          '📬 FirestoreTokenRepository: Token saved for user: $userId',
        );
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('🔴 FirestoreTokenRepository: Error saving token: $e');
      }
      rethrow;
    }
  }

  @override
  Future<void> deleteToken(String token) async {
    try {
      // Get the token document to find associated userId
      final tokenDoc = await _firestore
          .collection(_tokensCollection)
          .doc(token)
          .get();

      if (tokenDoc.exists) {
        final data = tokenDoc.data();
        final userId = data?['userId'] as String?;

        // Delete from global collection
        await _firestore.collection(_tokensCollection).doc(token).delete();

        // Delete from user's subcollection if exists
        if (userId != null && userId.isNotEmpty) {
          await _firestore
              .collection('users')
              .doc(userId)
              .collection('fcm_tokens')
              .doc(token)
              .delete();
        }
      }

      if (kDebugMode) {
        debugPrint('📬 FirestoreTokenRepository: Token deleted');
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('🔴 FirestoreTokenRepository: Error deleting token: $e');
      }
      rethrow;
    }
  }

  @override
  Future<List<String>> getTokensForUser(String userId) async {
    try {
      final snapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('fcm_tokens')
          .get();

      return snapshot.docs
          .map((doc) => doc.data()['token'] as String?)
          .whereType<String>()
          .toList();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('🔴 FirestoreTokenRepository: Error getting tokens: $e');
      }
      return [];
    }
  }

  /// Clean up stale tokens (tokens not updated in X days).
  ///
  /// Call this periodically to remove invalid tokens.
  Future<void> cleanupStaleTokens({int daysOld = 30}) async {
    try {
      final cutoff = DateTime.now().subtract(Duration(days: daysOld));

      final snapshot = await _firestore
          .collection(_tokensCollection)
          .where('updatedAt', isLessThan: Timestamp.fromDate(cutoff))
          .get();

      final batch = _firestore.batch();

      for (final doc in snapshot.docs) {
        batch.delete(doc.reference);

        // Also delete from user subcollection
        final userId = doc.data()['userId'] as String?;
        if (userId != null && userId.isNotEmpty) {
          batch.delete(
            _firestore
                .collection('users')
                .doc(userId)
                .collection('fcm_tokens')
                .doc(doc.id),
          );
        }
      }

      await batch.commit();

      if (kDebugMode) {
        debugPrint(
          '📬 FirestoreTokenRepository: Cleaned up ${snapshot.docs.length} stale tokens',
        );
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('🔴 FirestoreTokenRepository: Error cleaning up tokens: $e');
      }
    }
  }
}
