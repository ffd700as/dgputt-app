import 'package:dgputt/models/custom_game.dart';
import 'package:dgputt/models/own_game_way.dart';
import 'package:dgputt/utils/own_game_setup.dart';
import 'package:dgputt/utils/own_game_summary.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final draft = CustomGame.draft().config;

  test('every way can be told apart and is ready to save', () {
    for (final from in OwnGameWay.values) {
      for (final to in OwnGameWay.values) {
        final config = draft.playedAs(from).withFittingStations.playedAs(to);
        expect(config.way, to, reason: '$from to $to');
        final game = CustomGame(id: null, config: config.withFittingStations);
        expect(game.fault, isNull, reason: '$from to $to');
        expect(ownGameSummary(game.config).goal, isNotEmpty);
      }
    }
  });

  test('points left empty do not follow to where they do not count', () {
    final config = draft.copyWith(
      stations: [draft.stations.first.copyWith(weight: -1)],
    );
    expect(CustomGame(id: null, config: config).fault!.part, GamePart.stations);
    final survival = config.playedAs(OwnGameWay.survival);
    expect(CustomGame(id: null, config: survival).fault, isNull);
  });

  test('JYLY gives the distance in meters as points', () {
    final normal = draft.playedAs(OwnGameWay.makes).asJyly(1);
    expect(normal.stations.map((s) => s.distanceIndex), [1, 2, 3, 4, 5, 6]);
    expect(normal.stations.map((s) => s.weight), [5, 6, 7, 8, 9, 10]);
    expect(normal.asJyly(6).stations.map((s) => s.weight), [
      10,
      11,
      12,
      13,
      14,
      15,
    ]);
    expect(CustomGame(id: null, config: normal).fault, isNull);
  });

  test('a ladder can go inwards, and starts within the distances', () {
    expect(OwnGameSetup.ladderFrom(4, 2, 3).map((s) => s.distanceIndex), [
      4,
      3,
      2,
    ]);
    final far = draft.copyWith(
      stations: [draft.stations.first.copyWith(distanceIndex: 11)],
    );
    expect(far.suggestedLadder.map((s) => s.distanceIndex), [
      6,
      7,
      8,
      9,
      10,
      11,
    ]);
  });
}
