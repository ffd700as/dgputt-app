import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/utils/custom_game_session.dart';

/// How a finished round reads in the summary and on the share card.
typedef GameResult = ({
  /// The result the player's rounds are compared on.
  int value,

  /// Shown instead of [value] when it isn't a plain number.
  String? text,

  /// Best possible [value], when there is one.
  int? outOf,

  /// What [value] counts, when the number doesn't say it itself.
  String? caption,

  /// Every putt that could give points was made.
  bool flawless,
});

GameResult gameResultOf(CustomGameSession session) {
  final config = session.config;
  final value = session.statsRound!.score;
  final finished = !session.statsRound!.incomplete;
  final time = LeagueEventProvider.formatTime;
  return switch (config.roundEnd) {
    RoundEnd.allStations when config.isTimeLimit => (
      value: value,
      text: null,
      outOf: null,
      caption:
          'points in ${FormatConfig.timeLimitLabel(config.timeLimitSeconds)}',
      flawless: false,
    ),
    RoundEnd.allStations => (
      value: value,
      text: null,
      outOf: config.maxPoints,
      caption: config.isScoreTiesOnTime ? time(session.timeMs) : null,
      flawless: value == config.maxPoints,
    ),
    RoundEnd.targetScore when finished => (
      value: value,
      text: null,
      outOf: null,
      caption: 'stations to reach ${config.targetScore}',
      flawless: false,
    ),
    RoundEnd.targetScore => (
      value: value,
      text: '${session.points}',
      outOf: null,
      caption: 'points, target ${config.targetScore} not reached',
      flawless: false,
    ),
    RoundEnd.survival => (
      value: value,
      text: null,
      outOf: null,
      caption: value == 1 ? 'station played' : 'stations played',
      flawless: false,
    ),
    RoundEnd.time => (
      value: value,
      text: time(session.resultMs),
      outOf: null,
      caption: session.penaltySeconds > 0
          ? 'with ${session.penaltySeconds} s for misses'
          : null,
      flawless: false,
    ),
    RoundEnd.gauntlet when finished => (
      value: value,
      text: null,
      outOf: null,
      caption: 'putts to finish',
      flawless: false,
    ),
    RoundEnd.gauntlet => (
      value: value,
      text: 'Out of attempts',
      outOf: null,
      caption: null,
      flawless: false,
    ),
  };
}
