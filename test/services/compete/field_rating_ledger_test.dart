import 'package:dgputt/services/compete/rating/field_rating_ledger.dart';
import 'package:dgputt/services/compete/rating/field_rating_service.dart';
import 'package:dgputt/services/compete/rating/player_rating_store.dart';
import 'package:flutter_test/flutter_test.dart';

const String ratingId = 'event_e1_r0_field';
const String tokenA = 'aaaa1111';
const String tokenB = 'bbbb2222';

/// A `_competeMatches/ratings/{uid}` node holding [entries].
Map<dynamic, dynamic> node({
  int rating = 1500,
  int played = 4,
  Map<String, Object?>? entries,
}) {
  return <dynamic, dynamic>{
    'playerId': 'p1',
    'rating': rating,
    'ratedMatchesPlayed': played,
    'createdAt': 1000,
    if (entries != null) FieldRatingLedger.nodeKey: entries,
  };
}

/// One apply of [token] against [raw], as the transaction would do it.
Map<dynamic, dynamic> applied(
  Map<dynamic, dynamic> raw, {
  required int delta,
  String token = tokenA,
  int nowMs = 5000,
}) {
  if (!FieldRatingService.shouldMoveRating(
    raw,
    ratingId: ratingId,
    token: token,
    reversing: false,
  )) {
    return raw;
  }
  final int played = (raw['ratedMatchesPlayed'] as num).toInt();
  return Map<dynamic, dynamic>.from(
    PlayerRatingStore.updatedPlayerRatingMap(
      existing: raw,
      playerId: 'p1',
      resultRating: (raw['rating'] as num).toInt() + delta,
      ratedMatchesPlayed: played + 1,
      nowMs: nowMs,
      fieldEvents: FieldRatingLedger.withApplied(
        raw,
        ratingId: ratingId,
        token: token,
        nowMs: nowMs,
      ),
    ),
  );
}

/// One reversal of [token] against [raw], as the transaction would do it.
Map<dynamic, dynamic> reversed(
  Map<dynamic, dynamic> raw, {
  required int delta,
  String token = tokenA,
  int nowMs = 6000,
  bool legacyApplied = false,
}) {
  if (!FieldRatingService.shouldMoveRating(
    raw,
    ratingId: ratingId,
    token: token,
    reversing: true,
    legacyApplied: legacyApplied,
  )) {
    return raw;
  }
  final int played = (raw['ratedMatchesPlayed'] as num).toInt() - 1;
  return Map<dynamic, dynamic>.from(
    PlayerRatingStore.updatedPlayerRatingMap(
      existing: raw,
      playerId: 'p1',
      resultRating: (raw['rating'] as num).toInt() - delta,
      ratedMatchesPlayed: played < 0 ? 0 : played,
      nowMs: nowMs,
      fieldEvents: FieldRatingLedger.withReversed(
        raw,
        ratingId: ratingId,
        nowMs: nowMs,
      ),
    ),
  );
}

void main() {
  group('a rating that has never seen this round', () {
    test('moves, and records the round', () {
      final Map<dynamic, dynamic> after = applied(node(), delta: 12);
      expect(after['rating'], 1512);
      expect(after['ratedMatchesPlayed'], 5);
      expect(
        FieldRatingLedger.holds(after, ratingId: ratingId, token: tokenA),
        isTrue,
      );
    });
  });

  // Regression: the rating write and the claim's `applied` flag are separate
  // writes. A run that died between them left the player looking pending, and
  // the retry used to add the same delta, and a second rated round, on top.
  group('a retry after the run was interrupted', () {
    test('does not apply the same delta twice', () {
      final Map<dynamic, dynamic> once = applied(node(), delta: 12);
      // The claim flag never landed, so the next finish tries this player
      // again with the same result.
      final Map<dynamic, dynamic> twice = applied(once, delta: 12);

      expect(twice['rating'], 1512);
      expect(twice['ratedMatchesPlayed'], 5);
      expect(identical(twice, once), isTrue);
    });

    test('a third attempt changes nothing either', () {
      Map<dynamic, dynamic> raw = node();
      for (int i = 0; i < 3; i++) {
        raw = applied(raw, delta: -8);
      }
      expect(raw['rating'], 1492);
      expect(raw['ratedMatchesPlayed'], 5);
    });
  });

  group('a corrected result', () {
    test('reverses once, then applies the new one', () {
      final Map<dynamic, dynamic> first = applied(node(), delta: 12);
      final Map<dynamic, dynamic> unwound = reversed(first, delta: 12);
      expect(unwound['rating'], 1500);
      expect(unwound['ratedMatchesPlayed'], 4);
      expect(
        FieldRatingLedger.holds(unwound, ratingId: ratingId, token: tokenA),
        isFalse,
      );

      final Map<dynamic, dynamic> corrected = applied(
        unwound,
        delta: 5,
        token: tokenB,
      );
      expect(corrected['rating'], 1505);
      expect(corrected['ratedMatchesPlayed'], 5);
    });

    test('reversing twice only takes the delta back once', () {
      final Map<dynamic, dynamic> first = applied(node(), delta: 12);
      final Map<dynamic, dynamic> unwound = reversed(
        reversed(first, delta: 12),
        delta: 12,
      );
      expect(unwound['rating'], 1500);
      expect(unwound['ratedMatchesPlayed'], 4);
    });

    // A player credited but never flagged is invisible to the claim, so every
    // audited player is offered for reversal and their own ledger decides.
    test('reversing a player who was never credited leaves them alone', () {
      final Map<dynamic, dynamic> untouched = node(rating: 1480, played: 2);
      expect(reversed(untouched, delta: 12), same(untouched));
    });
  });

  // Rounds rated before the ledger existed have no entry, so the claim's own
  // applied flag is the only record that they were credited. Ignoring it would
  // stack a corrected delta on top of the one already in their rating.
  group('a round rated before the ledger existed', () {
    test('is still unwound on a correction', () {
      final Map<dynamic, dynamic> legacy = node(rating: 1512, played: 5);
      final Map<dynamic, dynamic> unwound = reversed(
        legacy,
        delta: 12,
        legacyApplied: true,
      );
      expect(unwound['rating'], 1500);
      expect(unwound['ratedMatchesPlayed'], 4);
    });

    test('is left alone when the claim never flagged it applied', () {
      final Map<dynamic, dynamic> legacy = node(rating: 1512, played: 5);
      expect(reversed(legacy, delta: 12), same(legacy));
    });

    test('an entry taken back already is not unwound a second time', () {
      final Map<dynamic, dynamic> unwound = reversed(
        applied(node(), delta: 12),
        delta: 12,
      );
      // The claim flag can still say applied, but the ledger settled it.
      expect(reversed(unwound, delta: 12, legacyApplied: true), same(unwound));
    });
  });

  group('the ledger itself', () {
    test('a different result for the same round is not held', () {
      final Map<dynamic, dynamic> after = applied(node(), delta: 12);
      expect(
        FieldRatingLedger.holds(after, ratingId: ratingId, token: tokenB),
        isFalse,
      );
    });

    test('survives a rating write that does not pass one in', () {
      final Map<dynamic, dynamic> after = applied(node(), delta: 12);
      // A cornhole match rating the same player must not wipe the record.
      final Map<String, Object?> viaMatch =
          PlayerRatingStore.updatedPlayerRatingMap(
            existing: after,
            playerId: 'p1',
            resultRating: 1600,
            ratedMatchesPlayed: 9,
            nowMs: 7000,
          );
      expect(
        FieldRatingLedger.holds(viaMatch, ratingId: ratingId, token: tokenA),
        isTrue,
      );
    });

    test('keeps the newest entries when it overflows', () {
      Map<dynamic, dynamic> raw = node();
      for (int i = 0; i < FieldRatingLedger.maxEntries + 5; i++) {
        raw = <dynamic, dynamic>{
          ...raw,
          FieldRatingLedger.nodeKey: FieldRatingLedger.withApplied(
            raw,
            ratingId: 'event_e${i}_r0_field',
            token: 'token$i',
            nowMs: 1000 + i,
          ),
        };
      }
      final Map<String, Object?> ledger = FieldRatingLedger.read(raw);
      expect(ledger.length, FieldRatingLedger.maxEntries);
      expect(ledger.containsKey('event_e0_r0_field'), isFalse);
      expect(
        ledger.containsKey(
          'event_e${FieldRatingLedger.maxEntries + 4}_r0_field',
        ),
        isTrue,
      );
    });

    test('a malformed node reads as empty and holds nothing', () {
      final Map<dynamic, dynamic> raw = <dynamic, dynamic>{
        FieldRatingLedger.nodeKey: 'not a map',
      };
      expect(FieldRatingLedger.read(raw), isEmpty);
      expect(
        FieldRatingLedger.holds(raw, ratingId: ratingId, token: tokenA),
        isFalse,
      );
      expect(
        FieldRatingService.shouldMoveRating(
          raw,
          ratingId: ratingId,
          token: tokenA,
          reversing: false,
        ),
        isTrue,
      );
    });
  });
}
