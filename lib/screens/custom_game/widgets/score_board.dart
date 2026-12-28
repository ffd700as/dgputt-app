import 'dart:math' as math;

import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/screens/custom_game/widgets/own_game_cards.dart';
import 'package:dgputt/screens/custom_game/widgets/station_list.dart';
import 'package:dgputt/screens/custom_game/widgets/station_scoresheet.dart';
import 'package:dgputt/utils/custom_game_session.dart';
import 'package:dgputt/utils/own_game_stats.dart';
import 'package:material_ui/material_ui.dart';

/// What the player sees while playing: the number the game is about, and the
/// stations, laid out for the way the game is played.
class ScoreBoard extends StatelessWidget {
  const ScoreBoard({
    super.key,
    required this.session,
    required this.color,
    required this.distances,
    required this.stats,
  });

  final CustomGameSession session;

  /// The game's colour.
  final Color color;

  /// Standard distance labels in the player's own unit.
  final List<String> distances;

  /// The player's earlier rounds of this game, or null until loaded.
  final OwnGameStats? stats;

  FormatConfig get _config => session.config;

  /// A random distance that isn't drawn yet shows what it can be, and one the
  /// player hasn't chosen yet a question mark.
  String _distance(StationDef station) => station.choosesDistance
      ? '?'
      : station.isRandom
      ? '${_label(station.distanceIndex!)} to '
            '${_label(station.maxDistanceIndex!)}'
      : _label(station.distanceIndex!);

  String _label(int index) => distances[math.min(index, distances.length - 1)];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        OwnGameCards(
          stats: stats,
          child: Column(
            children: [
              _puttFrom(),
              const VerticalGap.medium(),
              _number(context),
            ],
          ),
        ),
        const VerticalGap.medium(),
        ...switch (_config.roundEnd) {
          RoundEnd.allStations when _config.isByMakes => _byMakes(context),
          RoundEnd.allStations when _config.isTimeLimit => _timeLimit(context),
          RoundEnd.allStations => _score(context),
          RoundEnd.targetScore => _target(context),
          RoundEnd.survival => _survival(context),
          RoundEnd.time => _time(context),
          RoundEnd.gauntlet => _gauntlet(context),
        },
      ],
    );
  }

  Widget _puttFrom() {
    final putts = session.puttsNow;
    final word = putts == 1 ? 'putt' : 'putts';
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppText.body(
            _config.isSurvival ? 'Make $putts from ' : '$putts $word from ',
          ),
          AppText.body(_distance(session.station), fontWeight: FontWeight.bold),
        ],
      ),
    );
  }

  /// The number the game is about.
  Widget _number(BuildContext context) => switch (_config.roundEnd) {
    RoundEnd.allStations when _config.isByMakes => _Number(
      '${session.points}',
      'points',
    ),
    RoundEnd.allStations when _config.isTimeLimit => _Number(
      LeagueEventProvider.formatTime(_config.timeLimitMs - session.clockMs),
      session.timeIsUp ? "Time's up. Enter this station." : 'left',
      color: session.timeIsUp ? context.appColors.error : null,
    ),
    RoundEnd.allStations => _Number(
      '${session.points}',
      'points of ${_config.maxPoints}',
    ),
    RoundEnd.targetScore => _Number(
      '${math.max(0, _config.targetScore - session.points)}',
      'points to go',
    ),
    RoundEnd.survival => _Number(
      '${session.played}',
      '${session.played == 1 ? 'station' : 'stations'} played',
    ),
    RoundEnd.time => _Number(
      LeagueEventProvider.formatTime(session.resultMs),
      session.penaltySeconds == 0
          ? 'total time'
          : 'with ${session.penaltySeconds} s for ${session.missed} '
                '${session.missed == 1 ? 'miss' : 'misses'}',
    ),
    RoundEnd.gauntlet => _Number('${session.taken}', 'putts used'),
  };

  List<Widget> _score(BuildContext context) => [
    if (_config.isScoreTiesOnTime) ...[
      _clock(context),
      const VerticalGap.medium(),
    ],
    if (session.rounds > 1)
      _Line(_roundText, '${_puttsLeft()} putts left')
    else
      _Hint('${_puttsLeft()} putts left'),
    const VerticalGap.medium(),
    _strip(),
  ];

  String get _roundText => 'Round ${session.round} of ${session.rounds}';

  int _puttsLeft() =>
      _config.stations.skip(session.played).fold(0, (sum, s) => sum + s.putts);

  List<Widget> _byMakes(BuildContext context) => [
    _Line('Attempt ${session.played + 1} of ${_config.byMakesAttempts}', ''),
    const VerticalGap.small(),
    _ladder(
      done: (_) => false,
      note: (s) => '${s.weight} ${s.weight == 1 ? 'pt' : 'pts'} a hit',
    ),
    const VerticalGap.small(),
    const _Hint('Your makes pick the next station.'),
  ];

  List<Widget> _timeLimit(BuildContext context) => [
    AppText.heading2(
      '${session.points} ${session.points == 1 ? 'point' : 'points'}',
    ),
    const VerticalGap.medium(),
    _lapLine(),
    const VerticalGap.medium(),
    _strip(),
  ];

  List<Widget> _target(BuildContext context) {
    final target = _config.targetScore;
    final points = session.points;
    return [
      ClipRRect(
        borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
        child: LinearProgressIndicator(
          value: (points / target).clamp(0, 1).toDouble(),
          minHeight: 8,
          color: color,
          backgroundColor: context.appColors.textPrimary.withValues(
            alpha: 0.08,
          ),
        ),
      ),
      const VerticalGap.tiny(),
      _Line('$points points', 'Target $target'),
      const VerticalGap.medium(),
      _lapLine('${session.played} played'),
      const VerticalGap.medium(),
      _strip(),
      if (_config.isExactTarget) ...[
        const VerticalGap.medium(),
        _Hint('Hit $target exactly. Going past it scores 0 here.'),
      ],
    ];
  }

  List<Widget> _survival(BuildContext context) => [
    _lives(context),
    const VerticalGap.medium(),
    if (_config.stations.length > 1) ...[
      _lapLine(),
      const VerticalGap.medium(),
      _strip(),
      const VerticalGap.medium(),
    ],
    _Hint(switch (_config.survivalPutting) {
      _ when _config.lives == 1 => 'The first miss ends the round.',
      SurvivalPutting.fixedPutts => 'Every miss costs a life.',
      SurvivalPutting.makeAll =>
        'Putt until they are all in. Every miss costs a life.',
      SurvivalPutting.losePutts =>
        'Every miss is a life and a putt gone at the next station.',
    }),
    if (_config.isIncreasingSurvival)
      const _Hint('The distance goes up every time.'),
  ];

  Widget _lives(BuildContext context) {
    final colors = context.appColors;
    final left = session.livesLeft;
    final lost = _config.lives - left;
    if (_config.usesWord) {
      return Semantics(
        label: '$left of ${_config.lives} lives left',
        excludeSemantics: true,
        child: Wrap(
          spacing: context.appSpacing.verticalSm,
          children: [
            for (final (i, letter) in _config.horseWord.split('').indexed)
              AppText.heading1(
                letter,
                color: i < lost
                    ? colors.error
                    : colors.textMuted.withValues(alpha: 0.4),
              ),
          ],
        ),
      );
    }
    return Semantics(
      label: '$left of ${_config.lives} lives left',
      excludeSemantics: true,
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: context.appSpacing.verticalXs,
        children: [
          for (int i = 0; i < _config.lives; i++)
            Icon(
              i < left ? Icons.favorite : Icons.heart_broken,
              size: 32,
              color: i < left ? colors.error : colors.textMuted,
            ),
        ],
      ),
    );
  }

  List<Widget> _time(BuildContext context) {
    final from = session.roundStart;
    return [
      if (session.rounds > 1) ...[
        _Line(_roundText, ''),
        const VerticalGap.small(),
      ],
      StationList(
        current: session.played - from,
        rows: [
          for (int i = 0; i < session.stationsPerRound; i++)
            _timeRow(i + 1, from + i),
        ],
      ),
    ];
  }

  StationRow _timeRow(int number, int sequence) {
    final done = sequence < session.played;
    final station = sequence <= session.played
        ? session.stationAt(sequence)
        : _config.stations[sequence];
    return (
      number: number,
      distance: _distance(station),
      done: done,
      note: done
          ? '${session.hits[sequence]} of ${station.putts} · '
                '${LeagueEventProvider.formatTime(session.timeAt(sequence) ?? 0)}'
          : '',
    );
  }

  Widget _clock(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Icon(Icons.timer, color: context.appColors.textMuted),
      const HorizontalGap.tiny(),
      AppText.heading2(LeagueEventProvider.formatTime(session.timeMs)),
    ],
  );

  List<Widget> _gauntlet(BuildContext context) {
    final state = _config.gauntletState(session.hits, session.putts);
    final needed = _config.gauntletMakesNeeded(session.station);
    final putts = session.station.putts;
    final miss = switch (_config.gauntletAfterMiss) {
      GauntletMiss.tryAgain => 'If not, try again.',
      GauntletMiss.backOne => 'Miss them all and go back one.',
      GauntletMiss.backToStart => 'Miss them all and start over.',
    };
    return [
      _Line(
        _config.gauntletThereAndBack
            ? state.goingUp
                  ? 'On the way out'
                  : 'On the way back'
            : '',
        'Attempt ${session.played + 1} of ${_config.gauntletMaxAttempts}',
      ),
      const VerticalGap.small(),
      _ladder(
        done: (i) => state.goingUp ? i < state.station : i > state.station,
        note: (_) => '',
      ),
      const VerticalGap.small(),
      _Hint(
        'Make ${needed == putts ? 'all $putts' : needed} to move on. $miss',
      ),
    ];
  }

  /// The stations with the last one on top, as the ladder they are.
  Widget _ladder({
    required bool Function(int index) done,
    required String Function(StationDef station) note,
  }) {
    final stations = _config.stations;
    final last = stations.length - 1;
    return StationList(
      current: last - session.stationIndex,
      rows: [
        for (int i = last; i >= 0; i--)
          (
            number: i + 1,
            distance: _distance(
              i == session.stationIndex ? session.station : stations[i],
            ),
            done: done(i),
            note: note(stations[i]),
          ),
      ],
    );
  }

  /// Which lap it is, when the stations repeat.
  Widget _lapLine([String end = '']) {
    final laps = _config.hasLapLimit && !_config.isTimeLimit
        ? ' of ${_config.maxLaps}'
        : '';
    return _Line('Lap ${session.lap}$laps', end);
  }

  /// Hits at the stations of this lap; misses where those are entered.
  Widget _strip() {
    final from = _config.isCyclingRound ? session.lapStart : session.roundStart;
    return StationScoresheet(
      distances: [
        for (int i = 0; i < session.stationsPerRound; i++)
          _stripDistance(from + i),
      ],
      hits: session.hits.sublist(from),
    );
  }

  /// The boxes are too narrow for a range, so a distance still to be drawn is
  /// a question mark.
  String _stripDistance(int sequence) {
    if (sequence <= session.played) {
      return _distance(session.stationAt(sequence));
    }
    final station = _config.stationAtSequence(sequence);
    return station.isRandom ? '?' : _distance(station);
  }
}

/// The number the game is about, with what it counts.
class _Number extends StatelessWidget {
  const _Number(this.value, this.caption, {this.color});

  final String value;
  final String caption;
  final Color? color;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          value,
          style: context.appText.heading1.copyWith(
            fontSize: 48,
            height: 1.1,
            color: color,
            // Keeps a running clock from moving sideways.
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
      AppText.bodySmall(
        caption,
        color: context.appColors.textMuted,
        textAlign: TextAlign.center,
      ),
    ],
  );
}

class _Line extends StatelessWidget {
  const _Line(this.start, this.end);

  final String start;
  final String end;

  @override
  Widget build(BuildContext context) {
    final muted = context.appColors.textMuted;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(child: AppText.bodySmall(start, color: muted)),
        Flexible(child: AppText.bodySmall(end, color: muted)),
      ],
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => AppText.bodySmall(
    text,
    color: context.appColors.textMuted,
    textAlign: TextAlign.center,
  );
}
