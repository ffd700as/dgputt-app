import 'package:dgputt/models/format_config.dart';
import 'package:flutter_test/flutter_test.dart';

const _meters = ['4m', '5m', '6m'];
const _feet = ['13ft', '16ft', '20ft'];

FormatConfig _cfg(
  List<StationDef> stations, {
  StationDistanceMode? mode,
  String unit = 'feet',
}) => FormatConfig(
  id: 'custom',
  name: 'Test',
  version: 1,
  stations: stations,
  distanceUnit: unit,
  distanceMode: mode,
);

void main() {
  group('inferring the mode for formats saved before it existed', () {
    test('a typed distance means custom', () {
      final cfg = _cfg(const [
        StationDef(key: 'S1', putts: 2, customDistance: '10'),
      ]);
      expect(cfg.distanceMode, StationDistanceMode.custom);
    });

    test('a table index means standard', () {
      final cfg = _cfg(const [
        StationDef(key: 'S1', putts: 2, distanceIndex: 1),
      ]);
      expect(cfg.distanceMode, StationDistanceMode.standard);
    });

    test('nothing set means none', () {
      final cfg = _cfg(const [
        StationDef(key: 'S1', putts: 2, distanceIndex: -1),
      ]);
      expect(cfg.distanceMode, StationDistanceMode.none);
    });

    test('the built-in Stormputt formats read as standard', () {
      expect(
        BuiltInFormats.stormputt.distanceMode,
        StationDistanceMode.standard,
      );
    });
  });

  test('the mode survives a JSON round trip and stored mode wins', () {
    final cfg = _cfg(const [
      StationDef(key: 'S1', putts: 2, distanceIndex: -1),
    ], mode: StationDistanceMode.standard);
    final back = FormatConfig.fromJson(cfg.toJson());
    expect(back.distanceMode, StationDistanceMode.standard);
  });

  group('distance text', () {
    const station = StationDef(
      key: 'S1',
      putts: 2,
      distanceIndex: 1,
      customDistance: '12',
    );

    test('standard follows the viewer unit list, not the format unit', () {
      final cfg = _cfg(
        const [station],
        mode: StationDistanceMode.standard,
        unit: 'meter',
      );
      expect(cfg.stationDistanceText(station, _feet), '16ft');
      expect(cfg.stationDistanceText(station, _meters), '5m');
    });

    test('custom uses the format unit and never converts', () {
      final cfg = _cfg(
        const [station],
        mode: StationDistanceMode.custom,
        unit: 'meter',
      );
      expect(cfg.stationDistanceText(station, _feet), '12 m');
    });

    test('none shows nothing', () {
      final cfg = _cfg(const [station], mode: StationDistanceMode.none);
      expect(cfg.stationDistanceText(station, _feet), isNull);
    });

    test('standard with no distance picked shows nothing', () {
      const unset = StationDef(key: 'S1', putts: 2, distanceIndex: -1);
      final cfg = _cfg(const [unset], mode: StationDistanceMode.standard);
      expect(cfg.stationDistanceText(unset, _feet), isNull);
    });
  });

  group('normalizing keeps only the field the mode uses', () {
    const both = StationDef(
      key: 'S1',
      putts: 2,
      distanceIndex: 2,
      customDistance: '12',
    );

    test('standard drops the typed distance', () {
      final s = _cfg(
        const [both],
        mode: StationDistanceMode.standard,
      ).normalizedForDistanceMode().stations.single;
      expect(s.distanceIndex, 2);
      expect(s.customDistance, isNull);
      expect(s.isStandard, isTrue);
    });

    test('custom drops the table index', () {
      final s = _cfg(
        const [both],
        mode: StationDistanceMode.custom,
      ).normalizedForDistanceMode().stations.single;
      expect(s.distanceIndex, isNull);
      expect(s.customDistance, '12');
      expect(s.isStandard, isFalse);
    });

    test('none clears both', () {
      final s = _cfg(
        const [both],
        mode: StationDistanceMode.none,
      ).normalizedForDistanceMode().stations.single;
      expect(s.distanceIndex, -1);
      expect(s.customDistance, isNull);
    });

    test('the mode is pinned so it no longer depends on inference', () {
      final cfg = _cfg(const [
        StationDef(key: 'S1', putts: 2, distanceIndex: -1),
      ], mode: StationDistanceMode.standard).normalizedForDistanceMode();
      expect(cfg.storedDistanceMode, StationDistanceMode.standard);
    });
  });
}
