import 'package:dgputt/models/field_rating_audit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('FieldRatingAudit round trips through json', () {
    final audit = FieldRatingAudit(
      ratingId: 'event_abc_r0_field',
      eventId: 'abc',
      eventPath: '_leagues/l1/events/abc',
      roundIndex: 0,
      format: 'stormputt',
      fieldSize: 3,
      resultsHash: 'deadbeef',
      putts: 36,
      avgDistanceMeters: 7.5,
      puttFactor: 0.9486832980505138,
      distanceFactor: 1.0,
      effectiveK: 18.973665961010276,
      players: <String, FieldRatingPlayerAudit>{
        'u1': const FieldRatingPlayerAudit(
          uid: 'u1',
          place: 1,
          score: 30,
          ratingOld: 1500,
          ratingNew: 1509,
          expected: 0.5,
          actual: 1.0,
          confidence: 1.0,
          rawDelta: 9.486832980505138,
          roundedDelta: 9,
        ),
        'u2': const FieldRatingPlayerAudit(
          uid: 'u2',
          place: 2,
          score: 20,
          ratingOld: 1500,
          ratingNew: 1500,
          expected: 0.5,
          actual: 0.5,
          confidence: 1.0,
          rawDelta: 0.0,
          roundedDelta: 0,
        ),
        'u3': const FieldRatingPlayerAudit(
          uid: 'u3',
          place: 3,
          score: 10,
          ratingOld: 1500,
          ratingNew: 1491,
          expected: 0.5,
          actual: 0.0,
          confidence: 1.0,
          rawDelta: -9.486832980505138,
          roundedDelta: -9,
        ),
      },
      createdAt: DateTime.utc(2026, 9, 6, 12, 30),
    );

    final restored = FieldRatingAudit.fromJson(audit.toJson());

    expect(restored.ratingId, audit.ratingId);
    expect(restored.eventId, audit.eventId);
    expect(restored.eventPath, audit.eventPath);
    expect(restored.roundIndex, audit.roundIndex);
    expect(restored.format, audit.format);
    expect(restored.fieldSize, audit.fieldSize);
    expect(restored.resultsHash, audit.resultsHash);
    expect(restored.putts, audit.putts);
    expect(restored.avgDistanceMeters, audit.avgDistanceMeters);
    expect(restored.puttFactor, audit.puttFactor);
    expect(restored.distanceFactor, audit.distanceFactor);
    expect(restored.effectiveK, audit.effectiveK);
    expect(restored.createdAt, audit.createdAt);
    expect(restored.players.keys.toSet(), audit.players.keys.toSet());

    for (final String uid in audit.players.keys) {
      final original = audit.players[uid]!;
      final copy = restored.players[uid]!;
      expect(copy.uid, original.uid);
      expect(copy.place, original.place);
      expect(copy.score, original.score);
      expect(copy.ratingOld, original.ratingOld);
      expect(copy.ratingNew, original.ratingNew);
      expect(copy.expected, original.expected);
      expect(copy.actual, original.actual);
      expect(copy.confidence, original.confidence);
      expect(copy.rawDelta, original.rawDelta);
      expect(copy.roundedDelta, original.roundedDelta);
    }
  });

  test('missing fields fall back instead of throwing', () {
    final audit = FieldRatingAudit.fromJson(<dynamic, dynamic>{
      'ratingId': 'event_abc_r1_field',
      'players': <dynamic, dynamic>{
        'u1': <dynamic, dynamic>{'roundedDelta': -4},
      },
    });

    expect(audit.ratingId, 'event_abc_r1_field');
    expect(audit.fieldSize, 0);
    expect(audit.createdAt, DateTime.fromMillisecondsSinceEpoch(0));
    expect(audit.players['u1']!.roundedDelta, -4);
    expect(audit.players['u1']!.ratingOld, 0);
  });
}
