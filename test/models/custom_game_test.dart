import 'package:dgputt/models/custom_game.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/services/league/stations/format_config_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final CustomGame ladder = CustomGame.draft()
      .withName('Garage ladder')
      .withAddedStation()
      .withAddedStation();

  test('a new game only needs a name', () {
    expect(
      CustomGame.isPlayable(CustomGame.draft().withName('A').config),
      true,
    );
  });

  test('an added station is the last one, a distance further out', () {
    expect(ladder.config.stations.map((s) => s.distanceIndex), [1, 2, 3]);
    expect(ladder.config.stations.map((s) => s.key), ['S1', 'S2', 'S3']);
    expect(ladder.totalPutts, 15);
  });

  test('a station added at the longest distance stays there', () {
    final far = ladder.withStations([
      const StationDef(key: 'S1', distanceIndex: 11, putts: 1),
    ]).withAddedStation();
    expect(far.config.stations.last.distanceIndex, 11);
    expect(CustomGame.isPlayable(far.config), true);
  });

  test('points per hit decide the best possible score', () {
    final game = ladder.withStations([
      const StationDef(key: 'S1', distanceIndex: 1, putts: 5),
      const StationDef(key: 'S2', distanceIndex: 5, putts: 5, weight: 2),
    ]);
    expect(game.maxScore, 15);
    expect(game.scoreIsHits, false);
    expect(game.config.roundPoints([3, 4]), 11);
  });

  test('survives being stored', () {
    final stored = formatConfigToFlatDoc(
      name: ladder.name,
      config: ladder.config,
    );
    final read = formatConfigFromFlatDoc({
      ...stored,
      'stations': [
        for (final s in stored['stations'] as List)
          Map<String, dynamic>.from(s as Map),
      ],
      'practiceGame': true,
    });
    expect(CustomGame.isPlayable(read), true);
    expect(read.name, 'Garage ladder');
    expect(read.stations.map((s) => s.distanceIndex), [1, 2, 3]);
  });

  test('leaves out formats the practice screen cannot play', () {
    final cfg = ladder.config;
    expect(
      CustomGame.isPlayable(cfg.copyWith(roundEnd: RoundEnd.survival)),
      false,
    );
    expect(CustomGame.isPlayable(cfg.copyWith(saveToStats: false)), false);
    expect(
      CustomGame.isPlayable(
        cfg.copyWith(
          stations: [
            const StationDef(
              key: 'S1',
              distanceIndex: 1,
              putts: 2,
              points: StationPointsRules(allBonus: StationBonus(enabled: true)),
            ),
          ],
        ),
      ),
      false,
    );
  });
}
