import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/station_variant.dart';
import 'package:dgputt/services/league/stations/format_config_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const StationDef plain = StationDef(key: 'S1', putts: 3, distanceIndex: 1);

  test('is trimmed, saved and read back', () {
    final StationDef s = plain.withDescription('  Kneel down  ');
    expect(s.description, 'Kneel down');
    expect(StationDef.fromJson(s.toJson()).description, 'Kneel down');
  });

  test('blank removes it and leaves other metadata alone', () {
    final StationDef s = plain
        .copyWith(metadata: <String, dynamic>{'lane': 2})
        .withDescription('Kneel down');
    expect(s.metadata, {'lane': 2, 'description': 'Kneel down'});
    expect(s.withDescription('  ').metadata, {'lane': 2});
    expect(s.withDescription(null).description, isNull);
  });

  test('stations saved without one have none', () {
    final Map<String, dynamic> json = plain.toJson()..remove('metadata');
    expect(StationDef.fromJson(json).description, isNull);
  });

  test('is kept in a saved template', () {
    final FormatConfig cfg = FormatConfig.starter().copyWith(
      stations: [plain.withDescription('Kneel down')],
    );
    final FormatConfig back = formatConfigFromFlatDoc(
      formatConfigToFlatDoc(name: 'T', config: cfg),
    );
    expect(back.stations.single.description, 'Kneel down');
  });

  test('does not change which statistics the round belongs to', () {
    final FormatConfig cfg = FormatConfig.starter().copyWith(stations: [plain]);
    expect(
      StationVariant.idFor(
        cfg.copyWith(stations: [plain.withDescription('Kneel down')]),
      ),
      StationVariant.idFor(cfg),
    );
  });
}
