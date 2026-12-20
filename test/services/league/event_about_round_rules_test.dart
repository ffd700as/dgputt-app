import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/services/league/event_about_service.dart';
import 'package:flutter_test/flutter_test.dart';

const _escalating = StationDef(
  key: 'S1',
  putts: 3,
  distanceIndex: 1,
  points: StationPointsRules(scoring: StationScoring.escalating),
);
const _plain = StationDef(key: 'S2', putts: 3, distanceIndex: 2);

String _rules(List<StationDef> stations, {RoundEnd? roundEnd}) =>
    EventAboutService.winConditionDescription(
      FormatConfig.starter().copyWith(
        stations: stations,
        roundEnd: roundEnd ?? RoundEnd.allStations,
      ),
    );

void main() {
  test('how the round works explains escalating points', () {
    expect(
      _rules([_escalating]),
      'Play every station once. Most points wins. Points escalate: each make '
      'is worth more than the one before, so the 2nd make scores twice the '
      '1st and the 3rd three times.',
    );
    expect(_rules([_escalating, _plain]), contains('On escalating stations:'));
    expect(_rules([_plain]), isNot(contains('escalat')));
  });

  test('rounds not played for points leave it out', () {
    expect(
      _rules([_escalating], roundEnd: RoundEnd.gauntlet),
      isNot(contains('escalat')),
    );
  });
}
