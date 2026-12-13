import 'package:dgputt/services/compete/rating/player_rating_store.dart';
import 'package:firebase_database/firebase_database.dart';

/// One-shot reads of the shared `_competeMatches/ratings/{uid}` node.
///
/// Result cards only need the current number, so this skips the fuller
/// `PlayerRating` parse the rating services do.
class PlayerRatingLookup {
  const PlayerRatingLookup._();

  /// Current rating for [uid], or null when the player has never been rated.
  static Future<int?> currentRating(String uid, {DatabaseReference? db}) async {
    if (!PlayerRatingStore.isRealPlayer(uid)) return null;
    try {
      final DataSnapshot snapshot =
          await (db ?? FirebaseDatabase.instance.ref())
              .child('_competeMatches/ratings/$uid/rating')
              .get();
      return (snapshot.value as num?)?.toInt();
    } catch (_) {
      return null;
    }
  }
}
