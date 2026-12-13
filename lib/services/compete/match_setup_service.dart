import 'package:cloud_functions/cloud_functions.dart';
import 'package:dgputt/services/compete/rating/player_rating_config.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

class ChallengeableUser {
  const ChallengeableUser({
    required this.uid,
    required this.name,
    required this.rating,
  });

  final String uid;
  final String name;
  final int rating;
}

class CurrentMatchPlayer {
  const CurrentMatchPlayer({
    required this.uid,
    required this.name,
    required this.rating,
  });

  final String uid;
  final String name;
  final int rating;
}

class MatchSetupService {
  const MatchSetupService._();

  static DatabaseReference _ratingsRef(DatabaseReference db) =>
      db.child('_competeMatches/ratings');

  static Future<String> resolveCurrentPlayerName({
    required DatabaseReference db,
    required User currentUser,
  }) async {
    final String fallbackName =
        (currentUser.displayName ?? '').trim().isNotEmpty
        ? currentUser.displayName!.trim()
        : 'Player 1';

    try {
      final DataSnapshot userSnapshot = await db
          .child('_users/${currentUser.uid}')
          .get();
      if (userSnapshot.value is Map) {
        final Map<dynamic, dynamic> raw =
            userSnapshot.value! as Map<dynamic, dynamic>;
        final String displayName = (raw['displayName'] ?? '').toString().trim();
        if (displayName.isNotEmpty) {
          return displayName;
        }
      }
    } catch (_) {
      // Fall back to Firebase auth displayName if user lookup fails.
    }

    return fallbackName;
  }

  static Future<int> resolvePlayerRating({
    required DatabaseReference db,
    required String uid,
  }) async {
    if (uid.trim().isEmpty) {
      return PlayerRatingConfig.initialRating;
    }

    final DataSnapshot ratingSnapshot = await _ratingsRef(db).child(uid).get();
    if (ratingSnapshot.value is! Map) {
      return PlayerRatingConfig.initialRating;
    }
    return (ratingSnapshot.child('rating').value as num?)?.toInt() ??
        PlayerRatingConfig.initialRating;
  }

  static Future<CurrentMatchPlayer?> resolveCurrentPlayer({
    required DatabaseReference db,
    required User? currentUser,
  }) async {
    if (currentUser == null) {
      return null;
    }

    final List<Object> resolved = await Future.wait<Object>([
      resolveCurrentPlayerName(db: db, currentUser: currentUser),
      resolvePlayerRating(db: db, uid: currentUser.uid),
    ]);
    final String name = resolved[0] as String;
    final int rating = resolved[1] as int;
    return CurrentMatchPlayer(uid: currentUser.uid, name: name, rating: rating);
  }

  static Future<List<ChallengeableUser>> searchUsers({
    required String currentUid,
    required String searchTerm,
  }) async {
    if (searchTerm.length < 3) {
      return const [];
    }

    final callable = FirebaseFunctions.instance.httpsCallable('searchUsers');
    final response = await callable.call({'searchTerm': searchTerm});
    final List<dynamic> users =
        (response.data['users'] as List<dynamic>? ?? []);

    return users
        .whereType<Map>()
        .map((raw) {
          final String uid = (raw['id'] ?? '').toString().trim();
          final String name = (raw['displayName'] ?? '').toString().trim();
          if (uid.isEmpty || name.isEmpty || uid == currentUid) return null;
          return ChallengeableUser(
            uid: uid,
            name: name,
            rating:
                (raw['rating'] as num?)?.toInt() ??
                PlayerRatingConfig.initialRating,
          );
        })
        .whereType<ChallengeableUser>()
        .toList();
  }

  static Future<List<ChallengeableUser>> loadRecentOpponents({
    required DatabaseReference db,
    required String currentUid,
  }) async {
    if (currentUid.isEmpty) {
      return const [];
    }

    final DataSnapshot snapshot = await db
        .child('_competeMatches/byUser/$currentUid')
        .get();
    if (snapshot.value is! Map) {
      return const [];
    }

    final Map<dynamic, dynamic> raw = Map<dynamic, dynamic>.from(
      snapshot.value! as Map<dynamic, dynamic>,
    );
    final List<Map<String, dynamic>> entries =
        raw.values
            .whereType<Map>()
            .map((value) => Map<dynamic, dynamic>.from(value))
            .map((row) {
              final String opponentUid = (row['otherPlayerUid'] ?? '')
                  .toString();
              return <String, dynamic>{
                'uid': opponentUid,
                'name': (row['otherPlayerName'] ?? '').toString().trim(),
                'status': (row['status'] ?? '').toString(),
                'updatedAt': (row['updatedAt'] as num?)?.toInt() ?? 0,
              };
            })
            .where(
              (row) =>
                  row['status'] == 'finished' &&
                  (row['uid'] as String).isNotEmpty &&
                  (row['name'] as String).isNotEmpty &&
                  row['uid'] != currentUid &&
                  !(row['uid'] as String).startsWith('dummy_') &&
                  row['uid'] != 'BYE',
            )
            .toList()
          ..sort(
            (a, b) => (b['updatedAt'] as int).compareTo(a['updatedAt'] as int),
          );

    final List<Map<String, dynamic>> recent = <Map<String, dynamic>>[];
    final Set<String> seen = <String>{};
    for (final entry in entries) {
      final String uid = entry['uid'] as String;
      if (!seen.add(uid)) {
        continue;
      }
      recent.add(entry);
      if (recent.length == 5) {
        break;
      }
    }
    if (recent.isEmpty) {
      return const [];
    }

    final List<int> ratings = await Future.wait<int>(
      recent.map(
        (row) => resolvePlayerRating(db: db, uid: row['uid'] as String),
      ),
    );

    return List<ChallengeableUser>.generate(
      recent.length,
      (index) => ChallengeableUser(
        uid: recent[index]['uid'] as String,
        name: recent[index]['name'] as String,
        rating: ratings[index],
      ),
    );
  }
}
