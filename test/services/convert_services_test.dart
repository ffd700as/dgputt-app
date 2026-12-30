import 'package:flutter_test/flutter_test.dart';
import 'package:dgputt/services/data/convert_services.dart';

void main() {
  late ConvertServices convertServices;

  setUp(() {
    convertServices = ConvertServices();
  });

  group('convertDbGameString', () {
    test('converts standard game keys', () {
      expect(convertServices.convertDbGameString('stormputt'), 'StormPutt');
      expect(convertServices.convertDbGameString('stormputt18'), 'StormPutt18');
      expect(convertServices.convertDbGameString('jyly'), 'JYLY');
      expect(convertServices.convertDbGameString('jylylong'), 'JYLY Long');
    });

    test('converts game keys with variant suffixes', () {
      expect(convertServices.convertDbGameString('twenty6'), 'Twenty');
      expect(convertServices.convertDbGameString('fifty8'), 'Fifty');
      expect(convertServices.convertDbGameString('hundred10'), 'Hundred');
      expect(convertServices.convertDbGameString('shuffle03'), 'Shuffle');
      expect(convertServices.convertDbGameString('runsjo4'), 'Runsjø');
      expect(convertServices.convertDbGameString('survival2s'), 'Survival');
      expect(convertServices.convertDbGameString('froysa'), 'Frøysa');
    });

    test('converts cornhole variants (including legacy charlotte)', () {
      expect(convertServices.convertDbGameString('cornhole'), 'Cornhole');
      expect(convertServices.convertDbGameString('charlotte'), 'Cornhole');
    });

    test('names a putter battle, without a distance', () {
      expect(convertServices.convertDbGameString('puttinglab'), 'Putting Lab');
      expect(
        convertServices.convertDstIndexToMeterFeet('puttinglab').trim(),
        isEmpty,
      );
    });

    test('returns space for unknown game strings', () {
      expect(convertServices.convertDbGameString('unknown_game'), ' ');
    });
  });

  group('hitsAndPuttsPerDst', () {
    test('sums values for a given index and key', () {
      final items = [
        {
          'hits': [1, 2, 3],
          'putts': [2, 2, 2],
        },
        {
          'hits': [3, 1, 0],
          'putts': [3, 3, 3],
        },
      ];

      // hits at index 0: 1 + 3 = 4
      expect(convertServices.hitsAndPuttsPerDst(0, 'hits', items), 4);
      // putts at index 1: 2 + 3 = 5
      expect(convertServices.hitsAndPuttsPerDst(1, 'putts', items), 5);
    });
  });
}
