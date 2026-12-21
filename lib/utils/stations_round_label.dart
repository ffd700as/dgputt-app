import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/station_variant.dart';

/// How a stored Stations round shows in a list of rounds, or null when
/// [round] is another game's.
///
/// [format] is the format's name as the round was played. [label] says what
/// [value] counts, since it differs per win condition.
({String format, String value, String label})? stationsRoundLabel(Map round) {
  final RoundEnd? end = StationVariant.roundEndOf(round['game']?.toString());
  if (end == null) return null;
  final Object? details = round['stations'];
  final int score = (round['score'] as num?)?.toInt() ?? 0;
  return (
    format: details is Map ? (details['name']?.toString() ?? '') : '',
    value: end == RoundEnd.time ? _minutes(score) : '$score',
    label: switch (end) {
      RoundEnd.allStations => 'score',
      RoundEnd.targetScore || RoundEnd.survival => 'stations',
      RoundEnd.time => 'time',
      RoundEnd.gauntlet => 'putts',
    },
  );
}

String _minutes(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
