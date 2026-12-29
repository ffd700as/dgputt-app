import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/own_game_way.dart';
import 'package:dgputt/utils/own_game_setup.dart';

/// Sums up a game while it is set up: what it is about, and what that comes to
/// with the stations it has.
({String goal, String facts}) ownGameSummary(FormatConfig config) {
  final stations = countOf(config.stations.length, 'station');
  final putts = countOf(config.totalPutts * config.playedRounds, 'putt');
  return switch (config.way) {
    OwnGameWay.score => (
      goal: 'Most points wins.',
      facts: '$stations, $putts. Best possible: ${config.unrolled.maxPoints}.',
    ),
    OwnGameWay.clock => (
      goal:
          'Most points in '
          '${FormatConfig.timeLimitLabel(config.timeLimitSeconds)}.',
      facts: 'The stations repeat until time is up.',
    ),
    OwnGameWay.target => (
      goal:
          'Reach ${countOf(config.targetScore, 'point')} in as few stations '
          'as you can.',
      facts: config.hasLapLimit
          ? 'You have ${countOf(config.maxLaps, 'lap')}, at most '
                '${countOf(config.maxPoints * config.maxLaps, 'point')}.'
          : 'The stations repeat until you do.',
    ),
    OwnGameWay.survival => (
      goal: config.usesWord && config.lives > 1
          ? 'Keep going until you have spelled ${config.horseWord}.'
          : 'Keep going until you have missed '
                '${countOf(config.lives, 'time')}.',
      facts: config.hasLapLimit
          ? 'The stations repeat for up to ${countOf(config.maxLaps, 'lap')}.'
          : config.survivalIncreasing
          ? 'The distance goes up every time.'
          : 'The stations repeat as long as you last.',
    ),
    OwnGameWay.time => (
      goal: 'Fastest time wins.',
      facts:
          '$stations, $putts.'
          '${config.missPenaltySeconds > 0 ? ' Each miss adds ${config.missPenaltySeconds} s.' : ''}',
    ),
    OwnGameWay.gauntlet => (
      goal: 'Make ${_makesNeeded(config)} to move on. Fewest putts wins.',
      facts: config.gauntletThereAndBack
          ? '$stations, there and back.'
          : '$stations.',
    ),
    OwnGameWay.makes => (
      goal: 'Most points in ${countOf(config.byMakesAttempts, 'attempt')}.',
      facts: 'Make more to move further out.',
    ),
  };
}

String _makesNeeded(FormatConfig config) {
  final all = config.stations.every(
    (s) => config.gauntletMakesNeeded(s) == s.putts,
  );
  return all ? 'every putt' : '${config.gauntletMakesToAdvance}';
}

/// '1 lap', '3 laps'.
String countOf(int n, String one) => '$n ${n == 1 ? one : '${one}s'}';
