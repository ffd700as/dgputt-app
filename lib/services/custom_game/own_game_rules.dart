import 'package:dgputt/models/format_config.dart';

/// Explains how a game the player made is played, step by step, from the way
/// it is set up. [distances] are the standard distance labels in the player's
/// own unit.
List<String> ownGameRules(FormatConfig config, List<String> distances) => [
  _stations(config, distances),
  ...switch (config.roundEnd) {
    RoundEnd.allStations => _score(config),
    RoundEnd.targetScore => _target(config),
    RoundEnd.survival => _survival(config),
    RoundEnd.time => _time(config),
    RoundEnd.gauntlet => _gauntlet(config),
  },
];

String _count(int n, String one, [String? many]) =>
    '$n ${n == 1 ? one : many ?? '${one}s'}';

String _list(List<String> items) => items.length < 2
    ? items.join()
    : '${items.sublist(0, items.length - 1).join(', ')} and ${items.last}';

/// '3 stations, 5 putts each: 5m, 6m and 7m.'
String _stations(FormatConfig config, List<String> distances) {
  String distance(StationDef s) {
    String label(int i) => distances[i.clamp(0, distances.length - 1)];
    if (s.choosesDistance) return 'a distance you choose';
    final from = label(s.distanceIndex ?? 0);
    return s.isRandom
        ? 'a random distance from $from to ${label(s.maxDistanceIndex!)}'
        : from;
  }

  final stations = config.stations;
  final putts = stations.first.putts;
  if (config.isIncreasingSurvival) {
    return 'One station with ${_count(putts, 'putt')}. Start at '
        '${distance(stations.first)} and go one distance further out every '
        'time.';
  }
  if (stations.length == 1) {
    return 'One station: ${_count(putts, 'putt')} from '
        '${distance(stations.first)}.';
  }
  final samePutts = stations.every((s) => s.putts == putts);
  final sameDistance = stations.every(
    (s) => distance(s) == distance(stations.first),
  );
  final count = _count(stations.length, 'station');
  if (samePutts && sameDistance) {
    return '$count, ${_count(putts, 'putt')} each from '
        '${distance(stations.first)}.';
  }
  return samePutts
      ? '$count, ${_count(putts, 'putt')} each: '
            '${_list([for (final s in stations) distance(s)])}.'
      : '$count: ${_list([for (final s in stations) '${_count(s.putts, 'putt')} from ${distance(s)}'])}.';
}

List<String> _score(FormatConfig config) {
  if (config.isByMakes) {
    return [
      'Start at station ${config.stations.length}, the last one.',
      'Your makes pick the next station: none sends you to station 1, and '
          'each make is one station further.',
      ..._points(config),
      'You have ${_count(config.byMakesAttempts, 'attempt')}. Get as many '
          'points as you can.',
    ];
  }
  if (config.isTimeLimit) {
    return [
      'Press Start and play the stations in order. After the last one, start '
          'again from the first.',
      ..._points(config),
      'Get as many points as you can in '
          '${FormatConfig.timeLimitLabel(config.timeLimitSeconds)}. The '
          'station you are putting at when the time runs out still counts.',
    ];
  }
  return [
    _order(config),
    ..._points(config),
    'Get as many points as you can. The most you can get is '
        '${config.unrolled.maxPoints}.',
  ];
}

String _order(FormatConfig config) => config.playedRounds == 1
    ? 'Play every station once, in order.'
    : 'Play through all the stations ${config.playedRounds} times.';

const String _repeat =
    'Play the stations in order. After the last one, start again from the '
    'first.';

List<String> _target(FormatConfig config) => [
  _repeat,
  ..._points(config),
  'Reach ${_count(config.targetScore, 'point')} in as few stations as you '
      'can.',
  if (config.targetExact)
    'You have to hit ${config.targetScore} exactly. Close to it you get fewer '
        'putts, and going past it scores 0 at that station.',
  if (config.hasLapLimit)
    'The round ends after ${_count(config.maxLaps, 'lap')}, also short of the '
        'target.',
];

List<String> _survival(FormatConfig config) {
  final oneLife = config.lives == 1;
  return [
    if (!config.isIncreasingSurvival) _repeat,
    if (oneLife)
      'Make every putt. The first miss ends the round.'
    else ...[
      config.usesWord
          ? 'Every miss gives you a letter of ${config.horseWord}. With the '
                'whole word you are out.'
          : 'You have ${config.lives} lives, and every miss costs one.',
      switch (config.survivalPutting) {
        SurvivalPutting.fixedPutts =>
          'Take the putts of the station once, and enter how many you made.',
        SurvivalPutting.makeAll =>
          'Keep putting until all the putts of the station are made, and '
              'enter how many you missed on the way.',
        SurvivalPutting.losePutts =>
          'Putt with every putt you have left. The ones you miss are gone at '
              'the next station.',
      },
    ],
    if (config.hasLapLimit)
      'The round ends after ${_count(config.maxLaps, 'lap')}, also with lives '
          'left.',
    'Stay in for as many stations as you can.',
  ];
}

List<String> _time(FormatConfig config) => [
  _order(config),
  if (config.isContinuousTime)
    'One clock runs from Start until you press Stop at the last station. '
        'You can pause it between stations.'
  else
    'At every station, press Start, putt, press Stop and enter your hits.',
  if (config.missPenaltySeconds > 0)
    'Every miss adds ${config.missPenaltySeconds} s.',
  'Finish in as short a time as you can.',
];

List<String> _gauntlet(FormatConfig config) {
  final makes = config.gauntletMakesToAdvance;
  final notAll = config.stations.any(
    (s) => config.gauntletMakesNeeded(s) < s.putts,
  );
  return [
    notAll
        ? 'Make at least $makes of the putts at a station to move on.'
        : 'Make all the putts at a station to move on.',
    switch (config.gauntletAfterMiss) {
      GauntletMiss.tryAgain => 'If you make fewer, try the station again.',
      GauntletMiss.backOne =>
        'If you make none, go back one station. If you make some but not '
            'enough, try again.',
      GauntletMiss.backToStart =>
        'If you make none, start over from station 1. If you make one, go '
            'back one station. More, but not enough: try again.',
    },
    config.gauntletRoute == GauntletRoute.oneWay
        ? 'You finish when you clear the last station.'
        : 'Go out to the last station and back again. You finish when you '
              'clear station 1 on the way back.',
    'Use as few putts as you can. The round ends after '
        '${_count(config.gauntletMaxAttempts, 'attempt')} if you are not '
        'through.',
  ];
}

/// What a hit gives: one line when it is the same everywhere, else one per
/// station.
List<String> _points(FormatConfig config) {
  final each = [for (final s in config.stations) _pointsAt(config, s)];
  if (each.every((text) => text == each.first)) return [each.first];
  return [for (final (i, text) in each.indexed) 'Station ${i + 1}: $text'];
}

String _pointsAt(FormatConfig config, StationDef s) {
  final rules = s.points;
  final bonuses = rules.bonusesAllowed && !config.isTimeLimit;
  final extra = [
    if (bonuses && rules.firstBonus.enabled)
      '+${rules.firstBonus.points} for making the first putt',
    if (bonuses && rules.lastBonus.enabled)
      '+${rules.lastBonus.points} for making the last putt',
    if (bonuses && rules.allBonus.enabled)
      '+${rules.allBonus.points} for making them all',
  ];
  final hit = rules.scoring == StationScoring.escalating
      ? 'The first hit gives ${_count(s.weight, 'point')}, the second '
            '${s.weight * 2}, and so on.'
      : 'Every hit gives ${_count(s.weight, 'point')}.';
  return extra.isEmpty ? hit : '$hit Bonus: ${_list(extra)}.';
}
