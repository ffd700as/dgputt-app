import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/services/league/stations/round_format_groups.dart';
import 'package:flutter_test/flutter_test.dart';

FormatConfig _cfg(String name) => FormatConfig.starter(name: name);

LeagueEvent _event({
  int rounds = 1,
  String type = 'classic',
  Map<int, FormatConfig>? own,
}) => LeagueEvent(
  format: EventFormat.stations,
  type: type,
  rounds: rounds,
  formatConfig: _cfg('B'),
  roundFormats: own,
);

List<String> _labels(List<RoundFormatGroup> groups) => [
  for (final g in groups) '${g.label}: ${g.formatName}',
];

void main() {
  test('rounds with the same format share a group', () {
    expect(_labels(groupRoundFormats(_event(rounds: 3))), [
      'Rounds 1, 2 and 3: B',
    ]);
    expect(
      _labels(
        groupRoundFormats(_event(rounds: 4, own: {0: _cfg('A'), 2: _cfg('A')})),
      ),
      ['Rounds 1 and 3: A', 'Rounds 2 and 4: B'],
    );
  });

  test('a bracket plays the newest format from the next round on', () {
    expect(
      _labels(groupRoundFormats(_event(type: 'bracket', own: {0: _cfg('A')}))),
      ['Round 1: A', 'Round 2 on: B'],
    );
  });
}
