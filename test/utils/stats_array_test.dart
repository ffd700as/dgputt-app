import 'package:dgputt/utils/stats_array.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('statsIntAt', () {
    test('reads a list', () {
      expect(statsIntAt([1, 2, 3], 1), 2);
      expect(statsIntAt([1, 2, 3], 3), isNull);
      expect(statsIntAt([1, 2, 3], -1), isNull);
    });

    test('reads the sparse map shape Realtime Database returns', () {
      // A player who has only putted from index 7 gets no list at all.
      expect(statsIntAt({'7': 42}, 7), 42);
      expect(statsIntAt({'7': 42}, 3), isNull);
    });

    test('reads a map keyed by int as well as by string', () {
      expect(statsIntAt({7: 42}, 7), 42);
    });

    test('is null for a null or non-array value', () {
      expect(statsIntAt(null, 0), isNull);
      expect(statsIntAt('nonsense', 0), isNull);
    });

    test('truncates a stored double', () {
      expect(statsIntAt([1.9], 0), 1);
    });
  });

  group('statsArray', () {
    test('keeps a list at its own length', () {
      expect(statsArray([1, 2, 3]), [1, 2, 3]);
    });

    test('fills a sparse map out to its highest index', () {
      expect(statsArray({'2': 5}), [0, 0, 5]);
    });

    test('reads nulls inside a list as zero', () {
      expect(statsArray([1, null, 3]), [1, 0, 3]);
    });

    test('is empty when there is no array there', () {
      // The distinction the charts rely on: nothing stored draws no chart,
      // rather than a row of zeroes.
      expect(statsArray(null), isEmpty);
      expect(statsArray(<String, dynamic>{}), isEmpty);
      expect(statsArray(7), isEmpty);
    });
  });

  group('statsIntList', () {
    test('pads a short array out to the full ladder', () {
      expect(statsIntList([1, 2]), [1, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]);
      expect(statsIntList([1, 2]).length, distanceSlots);
    });

    test('fills the ladder from the sparse map shape', () {
      expect(statsIntList({'11': 3}).last, 3);
      expect(statsIntList({'11': 3}).length, distanceSlots);
    });

    test('is all zeroes when there is nothing stored', () {
      expect(statsIntList(null), List<int>.filled(distanceSlots, 0));
    });

    test('trims an over-long array to the requested length', () {
      expect(statsIntList(List<int>.filled(20, 1)).length, distanceSlots);
      expect(statsIntList([1, 2, 3], length: 2), [1, 2]);
    });
  });
}
