import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/own_game_way.dart';
import 'package:dgputt/screens/custom_game/widgets/setup_fields.dart';
import 'package:dgputt/utils/own_game_setup.dart';
import 'package:dgputt/utils/own_game_summary.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// How a game is played: which way, its main setting, and the rest under More
/// options.
class WaySection extends StatefulWidget {
  const WaySection({
    super.key,
    required this.config,
    required this.onChanged,
    required this.distances,
    this.choosing = false,
  });

  final FormatConfig config;
  final ValueChanged<FormatConfig> onChanged;

  /// Standard distance labels in the player's own unit.
  final List<String> distances;

  /// Whether every way shows from the start.
  final bool choosing;

  @override
  State<WaySection> createState() => _WaySectionState();
}

class _WaySectionState extends State<WaySection> {
  late bool _choosing = widget.choosing;

  FormatConfig get _config => widget.config;

  @override
  Widget build(BuildContext context) {
    final way = _config.way;
    if (_choosing) {
      return SetupCard(
        children: [
          for (final w in OwnGameWay.values)
            _WayRow(
              way: w,
              selected: w == way,
              trailing: w == way
                  ? Icon(
                      Icons.check_circle,
                      color: context.appColors.ctaPrimary,
                    )
                  : null,
              onTap: () {
                setState(() => _choosing = false);
                if (w != way) widget.onChanged(_config.playedAs(w));
              },
            ),
        ],
      );
    }
    final more = _more(way);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SetupCard(
          children: [
            _WayRow(
              way: way,
              trailing: AppText.body(
                'Change',
                color: context.appColors.ctaPrimary,
                fontWeight: FontWeight.bold,
              ),
              onTap: () => setState(() => _choosing = true),
            ),
            ..._main(way),
          ],
        ),
        if (more.isNotEmpty) ...[
          const VerticalGap.small(),
          SetupCard(
            children: [
              SetupExpander(
                // Another way starts with its options closed.
                key: ValueKey(way),
                summary: _summary(way),
                children: more,
              ),
            ],
          ),
        ],
      ],
    );
  }

  List<Widget> _main(OwnGameWay way) => switch (way) {
    OwnGameWay.score || OwnGameWay.time => const [],
    OwnGameWay.clock => [
      SetupStepper(
        label: 'Time',
        values: FormatConfig.timeLimitChoices,
        value: _config.timeLimitSeconds,
        textOf: FormatConfig.timeLimitLabel,
        onChanged: (v) =>
            widget.onChanged(_config.copyWith(timeLimitSeconds: v)),
      ),
    ],
    OwnGameWay.target => [
      SetupNumber(
        label: 'Points to reach',
        value: _config.targetScore,
        min: FormatConfig.minTargetScore,
        max: FormatConfig.maxTargetScore,
        onChanged: (v) => widget.onChanged(_config.copyWith(targetScore: v)),
      ),
    ],
    OwnGameWay.survival => [
      if (_config.usesWord)
        _WordField(
          word: _config.horseWord,
          onChanged: (v) => widget.onChanged(_config.copyWith(horseWord: v)),
        )
      else
        SetupStepper(
          label: 'Lives',
          values: [
            for (
              int n = FormatConfig.minSurvivalLives;
              n <= FormatConfig.maxSurvivalLives;
              n++
            )
              n,
          ],
          value: _config.survivalLives,
          onChanged: (v) =>
              widget.onChanged(_config.copyWith(survivalLives: v)),
        ),
    ],
    OwnGameWay.gauntlet => [_makesToMoveOn()],
    OwnGameWay.makes => [
      SetupStepper(
        label: 'Attempts',
        values: FormatConfig.byMakesAttemptChoices,
        value: _config.byMakesAttempts,
        onChanged: (v) =>
            widget.onChanged(_config.copyWith(byMakesAttempts: v)),
      ),
      SetupStepper(
        label: 'Putts per attempt',
        values: [for (int n = 1; n <= StationDef.maxPutts; n++) n],
        value: _config.stations.first.putts,
        onChanged: (v) => widget.onChanged(
          _config.copyWith(
            stations: [for (final s in _config.stations) s.copyWith(putts: v)],
          ),
        ),
      ),
    ],
  };

  Widget _makesToMoveOn() {
    final most = _config.stations.fold(
      1,
      (most, s) => s.putts > most ? s.putts : most,
    );
    final makes = _config.gauntletMakesToAdvance;
    return SetupStepper(
      label: 'Makes to move on',
      // All is stored as 0, whatever number of putts that is.
      values: [for (int n = 1; n < most; n++) n, 0],
      value: makes < most ? makes : 0,
      textOf: (v) => v == 0 ? 'All' : '$v',
      help: makes > 0 && makes < most
          ? 'A station with fewer putts needs them all.'
          : null,
      onChanged: (v) =>
          widget.onChanged(_config.copyWith(gauntletMakesToAdvance: v)),
    );
  }

  /// What the options of [way] are set to, in one line.
  String _summary(OwnGameWay way) => switch (way) {
    OwnGameWay.score || OwnGameWay.clock => '',
    OwnGameWay.target =>
      _config.targetExact ? 'Land on it exactly' : 'Going past it is fine',
    OwnGameWay.survival => [
      if (_config.lives > 1) _puttingText(_config.survivalPutting),
      _config.survivalIncreasing ? 'increasing distance' : 'fixed distances',
      _config.usesWord ? 'lives as a word' : 'lives as a number',
    ].join(', '),
    OwnGameWay.time =>
      '${_config.missPenaltySeconds == 0 ? 'No time for misses' : 'Each miss adds ${_config.missPenaltySeconds} s'}, '
          'clock ${_clockText(_config.timeMode).toLowerCase()}',
    OwnGameWay.gauntlet =>
      '${_config.gauntletRoute.label}, '
          '${_missText(_config.gauntletAfterMiss).toLowerCase()} after a '
          'miss, max ${countOf(_config.gauntletMaxAttempts, 'attempt')}',
    OwnGameWay.makes => 'Fill in as JYLY',
  };

  static String _puttingText(SurvivalPutting v) => switch (v) {
    SurvivalPutting.fixedPutts => 'Putt once each',
    SurvivalPutting.makeAll => 'Until all are in',
    SurvivalPutting.losePutts => 'Lose missed putts',
  };

  static String _clockText(TimeMode v) => switch (v) {
    TimeMode.perStation => 'Stops between stations',
    TimeMode.continuous => 'Runs all the time',
  };

  static String _missText(GauntletMiss v) => switch (v) {
    GauntletMiss.tryAgain => 'Try again',
    GauntletMiss.backOne => 'Back one',
    GauntletMiss.backToStart => 'Back to start',
  };

  List<Widget> _more(OwnGameWay way) => switch (way) {
    OwnGameWay.score || OwnGameWay.clock => const [],
    OwnGameWay.target => [
      SetupSwitch(
        label: 'Land on it exactly',
        help: _config.targetExact
            ? 'Close to it you get fewer putts, and going past it gives 0 '
                  'points at that station.'
            : 'Off: reaching it or going past it is enough.',
        value: _config.targetExact,
        onChanged: (v) => widget.onChanged(_config.copyWith(targetExact: v)),
      ),
    ],
    OwnGameWay.survival => [
      // With one life the first miss ends the game, however you putt.
      if (_config.lives > 1)
        SetupChoice(
          label: 'At each station',
          values: SurvivalPutting.values,
          selected: _config.survivalPutting,
          textOf: _puttingText,
          help: switch (_config.survivalPutting) {
            SurvivalPutting.fixedPutts =>
              'Take the putts once. Every miss costs a life.',
            SurvivalPutting.makeAll =>
              'Keep putting until every putt is made. Every miss costs a '
                  'life.',
            SurvivalPutting.losePutts =>
              'You start with one putt per life. The ones you miss are gone '
                  'at the next station.',
          },
          onChanged: (v) =>
              widget.onChanged(_config.copyWith(survivalPutting: v)),
        ),
      SetupSwitch(
        label: 'Increasing distance',
        help: _config.survivalIncreasing
            ? 'One station that gets one step longer every time.'
            : 'Off: you play the stations below.',
        value: _config.survivalIncreasing,
        onChanged: (v) =>
            widget.onChanged(_config.copyWith(survivalIncreasing: v)),
      ),
      SetupChoice(
        label: 'Lives as',
        values: const [SurvivalLivesStyle.count, SurvivalLivesStyle.word],
        selected: _config.survivalLivesStyle,
        textOf: (v) => v == SurvivalLivesStyle.count ? 'A number' : 'A word',
        help: _config.usesWord ? 'Every miss is a letter of the word.' : null,
        onChanged: (v) =>
            widget.onChanged(_config.copyWith(survivalLivesStyle: v)),
      ),
    ],
    OwnGameWay.time => [
      SetupStepper(
        label: 'Each miss adds',
        values: FormatConfig.missPenaltyChoices,
        value: _config.missPenaltySeconds,
        textOf: (v) => v == 0 ? 'Nothing' : '$v s',
        onChanged: (v) =>
            widget.onChanged(_config.copyWith(missPenaltySeconds: v)),
      ),
      SetupChoice(
        label: 'The clock',
        values: TimeMode.values,
        selected: _config.timeMode,
        textOf: _clockText,
        help: _config.timeMode == TimeMode.continuous
            ? 'One clock from the first station to the last.'
            : 'You start and stop it at every station.',
        onChanged: (v) => widget.onChanged(_config.copyWith(timeMode: v)),
      ),
    ],
    OwnGameWay.gauntlet => [
      SetupChoice(
        label: 'Route',
        values: GauntletRoute.values,
        selected: _config.gauntletRoute,
        textOf: (v) => v.label,
        help: _config.gauntletRoute == GauntletRoute.oneWay
            ? 'From the first station to the last.'
            : 'To the last station and back to the first.',
        onChanged: (v) => widget.onChanged(_config.copyWith(gauntletRoute: v)),
      ),
      SetupChoice(
        label: 'After a miss',
        values: GauntletMiss.values,
        selected: _config.gauntletAfterMiss,
        textOf: _missText,
        help: switch (_config.gauntletAfterMiss) {
          GauntletMiss.tryAgain => 'Stay on the station until you clear it.',
          GauntletMiss.backOne =>
            'None made: back one station. Some made, but not enough: stay.',
          GauntletMiss.backToStart =>
            'None made: back to the start. One made: back one station. More, '
                'but not enough: stay.',
        },
        onChanged: (v) =>
            widget.onChanged(_config.copyWith(gauntletAfterMiss: v)),
      ),
      SetupStepper(
        label: 'Max attempts',
        values: FormatConfig.gauntletAttemptChoices,
        value: _config.gauntletMaxAttempts,
        help: 'The game ends here if you are not through.',
        onChanged: (v) =>
            widget.onChanged(_config.copyWith(gauntletMaxAttempts: v)),
      ),
    ],
    OwnGameWay.makes => [
      SetupChoice(
        label: 'Fill in as JYLY',
        // Where the six distances start.
        values: const [1, 6],
        selected: null,
        textOf: (first) =>
            '${first == 1 ? 'Normal' : 'Long'}, ${widget.distances[first]} to '
            '${widget.distances[first + 5]}',
        help:
            '5 putts, 20 attempts, and each station gives its distance in '
            'meters as points per hit. Change anything after.',
        onChanged: (first) => widget.onChanged(_config.asJyly(first)),
      ),
    ],
  };
}

class _WayRow extends StatelessWidget {
  const _WayRow({
    required this.way,
    required this.onTap,
    this.selected = false,
    this.trailing,
  });

  final OwnGameWay way;
  final VoidCallback onTap;
  final bool selected;
  final Widget? trailing;

  static const double _iconSize = 40;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final tint = colors.ctaPrimary.withValues(alpha: 0.12);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? tint : colors.surface.withValues(alpha: 0),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: context.appSpacing.verticalMd,
              vertical: context.appSpacing.verticalSm,
            ),
            child: Row(
              children: [
                Container(
                  width: _iconSize,
                  height: _iconSize,
                  decoration: BoxDecoration(
                    color: tint,
                    borderRadius: BorderRadius.circular(
                      context.appDimensions.radiusMedium,
                    ),
                  ),
                  child: Icon(way.icon, color: colors.ctaPrimary),
                ),
                const HorizontalGap.medium(),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppText.body(way.label, fontWeight: FontWeight.bold),
                      AppText.bodySmall(
                        way.description,
                        color: colors.textMuted,
                      ),
                    ],
                  ),
                ),
                if (trailing case final trailing?) ...[
                  const HorizontalGap.small(),
                  trailing,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The word that is spelled with the misses.
class _WordField extends StatefulWidget {
  const _WordField({required this.word, required this.onChanged});

  final String word;
  final ValueChanged<String> onChanged;

  @override
  State<_WordField> createState() => _WordFieldState();
}

class _WordFieldState extends State<_WordField> {
  late final TextEditingController _text = TextEditingController(
    text: widget.word,
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final length = widget.word.length;
    return Padding(
      padding: EdgeInsets.all(context.appSpacing.verticalMd),
      child: TextField(
        controller: _text,
        textCapitalization: TextCapitalization.characters,
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp('[A-Za-z]')),
          LengthLimitingTextInputFormatter(FormatConfig.maxHorseLetters),
          TextInputFormatter.withFunction(
            (_, next) => next.copyWith(text: next.text.toUpperCase()),
          ),
        ],
        decoration: InputDecoration(
          labelText: 'Word',
          helperText:
              '$length ${length == 1 ? 'life' : 'lives'}, max '
              '${FormatConfig.maxHorseLetters} letters',
        ),
        onChanged: widget.onChanged,
      ),
    );
  }
}
