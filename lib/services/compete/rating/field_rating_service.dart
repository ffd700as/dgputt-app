import 'package:cloud_functions/cloud_functions.dart';
import 'package:dgputt/models/field_rating_audit.dart';
import 'package:dgputt/services/compete/rating/field_rating_ledger.dart';
import 'package:dgputt/services/compete/rating/player_rating_config.dart';
import 'package:dgputt/services/compete/rating/player_rating_store.dart';
import 'package:firebase_database/firebase_database.dart';

/// One entrant's score for a field round, before ratings are read.
class FieldRatingEntry {
  const FieldRatingEntry({required this.uid, required this.score});

  final String uid;
  final int score;
}

/// Context stored alongside the claim so an audit is traceable to its event.
class FieldRatingMeta {
  const FieldRatingMeta({
    required this.eventId,
    required this.eventPath,
    required this.roundIndex,
    required this.format,
  });

  final String eventId;
  final String eventPath;
  final int roundIndex;

  /// 'stormputt' or 'stations'.
  final String format;
}

/// What one call to [FieldRatingService.applyFieldRatingUpdate] did.
enum FieldRatingStatus {
  /// Deltas were computed and applied, or a partial run was resumed.
  applied,

  /// The stored result already covers these scores. Nothing was written.
  unchanged,

  /// The round could not be rated: too few real entrants, or another client
  /// holds the claim.
  skipped,
}

class FieldRatingOutcome {
  const FieldRatingOutcome({required this.status, this.audit});

  const FieldRatingOutcome.skipped()
    : status = FieldRatingStatus.skipped,
      audit = null;

  final FieldRatingStatus status;

  /// Present only when the caller still has work to do: the fresh audit after
  /// an apply, or the stored audit when an unchanged round never got its round
  /// summaries written. Null on an unchanged round that is fully settled, so
  /// the common re-finish costs no audit download.
  final FieldRatingAudit? audit;
}

/// A decoded `fieldEvents/{ratingId}` claim node.
///
/// Pure, so the re-finish decision can be tested without a database.
class FieldRatingClaimState {
  const FieldRatingClaimState({
    required this.status,
    required this.resultsHash,
    required this.summariesWritten,
    required this.appliedUids,
  });

  final String status;
  final String resultsHash;
  final bool summariesWritten;
  final Set<String> appliedUids;

  bool get isApplied => status == 'applied';

  /// The stored result already covers [hash]: a re-finish with no score edits.
  bool isNoOpFor(String hash) => isApplied && resultsHash == hash;

  /// A result is stored, but for different scores: reverse it before reapplying.
  bool isCorrectionFor(String hash) =>
      resultsHash.isNotEmpty && resultsHash != hash;

  /// A previous run for the same scores died partway: keep its applied flags.
  bool isResumeFor(String hash) =>
      !isCorrectionFor(hash) && resultsHash == hash;

  factory FieldRatingClaimState.fromClaim(Map<dynamic, dynamic> claim) {
    final dynamic players = claim['players'];
    final Set<String> applied = <String>{};
    if (players is Map) {
      for (final MapEntry<dynamic, dynamic> e in players.entries) {
        if (e.value is Map && (e.value as Map)['applied'] == true) {
          applied.add(e.key.toString());
        }
      }
    }
    return FieldRatingClaimState(
      status: (claim['status'] ?? '').toString(),
      resultsHash: (claim['resultsHash'] ?? '').toString(),
      summariesWritten: claim['summariesWritten'] == true,
      appliedUids: applied,
    );
  }
}

/// Rates field events (Stormputt, Stations), one round at a time.
///
/// The rating is computed and written by the applyFieldRating Cloud Function
/// (functions/helpers/rating/fieldRating.js), which only an admin of the
/// event may call. It keeps the claim (`fieldEvents/{ratingId}`), the audit
/// (`fieldRatingResults/{ratingId}`) and each player's ledger exactly as the
/// app did, so older app versions rating the same round cannot rate it twice.
class FieldRatingService {
  const FieldRatingService._();

  /// Bumped whenever the stored rating stops being reproducible from the
  /// inputs the previous version hashed.
  ///
  /// Part of [resultsHash], so a re-finish after an algorithm change is seen
  /// as a correction instead of a no-op.
  static const int ratingAlgorithmVersion = 1;

  /// Stable fingerprint of everything the rating for a round is computed from.
  ///
  /// Scores alone are not enough: the same scores rate differently once a TD
  /// reopens the event and edits the Stormputt putts or the Stations setup, so
  /// the putt count, the average distance and the format are fingerprinted
  /// too. Leaving them out made such a re-finish take the no-op path and keep
  /// ratings computed from the old configuration.
  ///
  /// 32-bit FNV-1a over the sorted `uid:score` pairs plus the configuration.
  /// Deterministic across runs and platforms, which `String.hashCode` is not.
  static String resultsHash({
    required List<FieldRatingEntry> entrants,
    required int putts,
    required double avgDistanceMeters,
    required String format,
  }) {
    final List<String> parts = <String>[
      for (final FieldRatingEntry e in entrants) '${e.uid}:${e.score}',
    ]..sort();
    // Fixed precision so a double that prints differently across platforms
    // cannot change the fingerprint on its own.
    final String config =
        'v$ratingAlgorithmVersion|$format|putts=$putts|'
        'dist=${avgDistanceMeters.toStringAsFixed(4)}';
    const int mask = 0xffffffff;
    int hash = 0x811c9dc5;
    for (final int unit in '${parts.join('|')}#$config'.codeUnits) {
      hash = (hash ^ unit) & mask;
      hash = (hash * 0x01000193) & mask;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }

  /// Rates one round of one field event, or resumes/corrects a previous run.
  static Future<FieldRatingOutcome> applyFieldRatingUpdate({
    required DatabaseReference db,
    required String ratingId,
    required List<FieldRatingEntry> entrants,
    required int putts,
    required double avgDistanceMeters,
    required FieldRatingMeta meta,
  }) async {
    if (ratingId.trim().isEmpty) {
      throw ArgumentError.value(ratingId, 'ratingId', 'must not be empty');
    }

    final List<FieldRatingEntry> realEntrants = <FieldRatingEntry>[
      for (final FieldRatingEntry e in entrants)
        if (PlayerRatingStore.isRealPlayer(e.uid)) e,
    ];
    if (realEntrants.length < PlayerRatingConfig.fieldMinEntrants) {
      return const FieldRatingOutcome.skipped();
    }

    final HttpsCallableResult<dynamic> result = await FirebaseFunctions.instance
        .httpsCallable(
          'applyFieldRating',
          options: HttpsCallableOptions(timeout: const Duration(minutes: 3)),
        )
        .call(<String, Object>{
          'ratingId': ratingId,
          'entrants': <Map<String, Object>>[
            for (final FieldRatingEntry e in realEntrants)
              <String, Object>{'uid': e.uid, 'score': e.score},
          ],
          'putts': putts,
          'avgDistanceMeters': avgDistanceMeters,
          'meta': <String, Object>{
            'eventId': meta.eventId,
            'eventPath': meta.eventPath,
            'roundIndex': meta.roundIndex,
            'format': meta.format,
          },
        });

    final Object? data = result.data;
    if (data is! Map) return const FieldRatingOutcome.skipped();
    final Object? rawAudit = data['audit'];
    final FieldRatingAudit? audit = rawAudit is Map
        ? FieldRatingAudit.fromJson(Map<dynamic, dynamic>.from(rawAudit))
        : null;
    switch (data['status']) {
      case 'applied':
        return FieldRatingOutcome(
          status: FieldRatingStatus.applied,
          audit: audit,
        );
      case 'unchanged':
        return FieldRatingOutcome(
          status: FieldRatingStatus.unchanged,
          audit: audit,
        );
      default:
        return const FieldRatingOutcome.skipped();
    }
  }

  /// Whether this player's rating still has to move for [ratingId].
  ///
  /// Pure, so the retry protocol can be tested without a database: an apply
  /// runs only while the ledger does not already hold [token], and a reversal
  /// only while it does.
  ///
  /// [legacyApplied] is the claim's own applied flag, and only ever unwinds a
  /// round that was rated before the ledger existed: such a player has no
  /// entry to go by, and leaving them credited would stack a corrected delta
  /// on top of the one already in their rating.
  static bool shouldMoveRating(
    Map<dynamic, dynamic> raw, {
    required String ratingId,
    required String token,
    required bool reversing,
    bool legacyApplied = false,
  }) {
    final bool holds = FieldRatingLedger.holds(
      raw,
      ratingId: ratingId,
      token: token,
    );
    if (!reversing) return !holds;
    if (holds) return true;
    return legacyApplied &&
        !FieldRatingLedger.hasEntry(raw, ratingId: ratingId);
  }
}
