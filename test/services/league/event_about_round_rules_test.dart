import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/services/league/event_about_service.dart';
import 'package:flutter_test/flutter_test.dart';

const _plain = StationDef(key: 'S1', putts: 3, distanceIndex: 1);

String _rules({RoundEnd roundEnd = RoundEnd.allStations, bool esc = true}) =>
    EventAboutService.winConditionDescription(
      FormatConfig.starter().copyWith(stations: [_plain], roundEnd: roundEnd),
      escalating: esc,
    );

void main() {
  test('how the round works says escalating points in one sentence', () {
    expect(
      _rules(),
      'Play every station once. Most points wins. Each make scores more '
      'than the one before.',
    );
    expect(_rules(esc: false), 'Play every station once. Most points wins.');
  });

  test('rounds not played for points leave it out', () {
    expect(_rules(roundEnd: RoundEnd.gauntlet), isNot(contains('Each make')));
  });
}
