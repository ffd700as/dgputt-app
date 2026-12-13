import 'package:flutter_test/flutter_test.dart';
import 'package:dgputt/models/round.dart';

void main() {
  group('Round.fromJson', () {
    test('parses a complete round correctly', () {
      final json = {
        'uid': 'user123',
        'dst': '6m',
        'game': 'stormputt',
        'score': 18,
        'putts': 20,
        'hits': 18,
        'misses': 2,
        'totalScore': 18,
        'percentHits': 0.9,
        'hitsPerDst': [2, 2, 2, 2, 2, 2, 2, 1, 1, 1, 1, 0],
        'puttsPerDst': [2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 0, 0],
        'finished': true,
        'rated': true,
      };

      final round = Round.fromJson(json);

      expect(round.uid, 'user123');
      expect(round.game, 'stormputt');
      expect(round.score, 18);
      expect(round.putts, 20);
      expect(round.hits, 18);
      expect(round.percentHits, 0.9);
      expect(round.finished, true);
      expect(round.hitsPerDst, hasLength(12));
    });

    test('handles missing optional fields gracefully', () {
      final json = <String, dynamic>{
        'uid': 'user456',
        'game': 'twenty',
        'score': 15,
        'putts': 20,
        'hits': 15,
      };

      final round = Round.fromJson(json);

      expect(round.uid, 'user456');
      expect(round.tags, isNull);
      expect(round.hitsPerDst, isNull);
      expect(round.rated, true); // defaults to true
      expect(round.dns, isNull);
      expect(round.dnf, isNull);
    });

    test('toJson round-trips correctly', () {
      final original = Round(
        uid: 'user789',
        game: 'jyly',
        score: 42,
        putts: 50,
        hits: 42,
        misses: 8,
        percentHits: 0.84,
        finished: true,
        rated: true,
        date: DateTime(2026, 2, 21),
        tags: ['practice', 'indoor'],
      );

      final json = original.toJson();
      final restored = Round.fromJson({
        ...json,
        'date': json['date'] != null ? DateTime.parse(json['date']) : null,
      });

      expect(restored.uid, original.uid);
      expect(restored.game, original.game);
      expect(restored.score, original.score);
      expect(restored.hits, original.hits);
      expect(restored.tags, ['practice', 'indoor']);
    });
  });
}
