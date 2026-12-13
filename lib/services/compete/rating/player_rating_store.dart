import 'package:dgputt/models/player_rating.dart';
import 'package:dgputt/services/compete/rating/field_rating_ledger.dart';
import 'package:dgputt/services/compete/rating/player_rating_config.dart';
import 'package:dgputt/services/compete/rating/player_rating_engine.dart';

/// Shared shaping of the `_competeMatches/ratings/{uid}` node.
///
/// Both the two-player [PlayerRatingService] and the field-event
/// [FieldRatingService] go through here so the node keeps one shape.
class PlayerRatingStore {
  const PlayerRatingStore._();

  /// Reads a rating node, falling back to a fresh unrated player.
  static PlayerRating playerFromRaw(String uid, Map<dynamic, dynamic> raw) {
    if (raw.isNotEmpty) {
      return PlayerRating.fromJson(uid, raw);
    }

    final DateTime now = DateTime.now();
    return PlayerRating(
      playerId: uid,
      rating: PlayerRatingConfig.initialRating,
      ratedMatchesPlayed: 0,
      provisionalConfidence: PlayerRatingEngine.computePlayerConfidence(0),
      createdAt: now,
      updatedAt: now,
    );
  }

  /// The node to write for a player whose rating just moved.
  ///
  /// The whole node is replaced, so [fieldEvents] carries the field-rating
  /// ledger through: left null it keeps whatever the player already had, which
  /// is what every caller but the field service wants. A cornhole match must
  /// not wipe the record of which field events are already counted.
  static Map<String, Object?> updatedPlayerRatingMap({
    required Map<dynamic, dynamic> existing,
    required String playerId,
    required int resultRating,
    required int ratedMatchesPlayed,
    required int nowMs,
    Map<String, Object?>? fieldEvents,
  }) {
    final int createdAt = (existing['createdAt'] as num?)?.toInt() ?? nowMs;
    final Object? ledger = fieldEvents ?? existing[FieldRatingLedger.nodeKey];
    return <String, Object?>{
      'playerId': playerId,
      'rating': resultRating,
      'ratedMatchesPlayed': ratedMatchesPlayed,
      'provisionalConfidence': PlayerRatingEngine.computePlayerConfidence(
        ratedMatchesPlayed,
      ),
      'lastRatedAt': nowMs,
      'createdAt': createdAt,
      'updatedAt': nowMs,
      if (ledger != null) FieldRatingLedger.nodeKey: ledger,
    };
  }

  /// Dummies, BYEs and blank uids never carry a rating.
  static bool isRealPlayer(String uid) {
    if (uid.trim().isEmpty) return false;
    if (uid == 'BYE') return false;
    if (uid.startsWith('dummy_')) return false;
    return true;
  }
}
