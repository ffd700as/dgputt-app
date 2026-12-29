import 'package:dgputt/components/themed_toggle.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/utils/next_station.dart';
import 'package:dgputt/providers/setting_provider.dart';

import 'dart:math' as math;

import 'package:dgputt/screens/league/views/event/components/stations_sheets.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';

/// A compact editor for the Stations format.
///
/// Parents pass the current [initialConfig], a flag indicating whether the
/// structure is locked (i.e., scoring has begun), a list of
/// [meterDistances]/[feetDistances] (labels from SettingsProvider), and get
/// changes via [onChanged]. This widget does not write to the database; it only
/// emits updated [FormatConfig] objects.
class StationsEditor extends StatefulWidget {
  /// Create a Stations editor.
  const StationsEditor({
    super.key,
    required this.initialConfig,
    required this.structureLocked,
    required this.meterDistances,
    required this.feetDistances,
    required this.availableTags,
    required this.onChanged,
    this.existingNames = const {},
    this.winConditionLocked = false,
    this.personalGame = false,
  });

  /// The config to edit.
  final FormatConfig initialConfig;

  /// If true, add/delete/reorder, distances and putts are locked.
  final bool structureLocked;

  /// If true, the win condition can't change: the event has other rounds,
  /// and every round's scores add up under the same one.
  final bool winConditionLocked;

  /// A game someone made to practice alone. Every rule is the same as in an
  /// event, but its name is edited elsewhere, distances are always standard,
  /// and what only matters to a group (labels, descriptions, tags) is left
  /// out.
  final bool personalGame;

  /// Labels for standard distances in meters.
  final List<String> meterDistances;

  /// Labels for standard distances in feet.
  final List<String> feetDistances;

  /// List of global tags the user can pick from.
  final List<String> availableTags;

  /// Called whenever a valid new config is produced.
  final ValueChanged<FormatConfig> onChanged;

  /// Existing format names (lowercased) used to enforce uniqueness.
  final Set<String> existingNames;

  @override
  State<StationsEditor> createState() => _StationsEditorState();
}

class _StationsEditorState extends State<StationsEditor> {
  late List<StationDef> _stations;
  late TextEditingController _nameCtrl;
  late String _distanceUnit;
  late StationDistanceMode _distanceMode;
  late RoundEnd _roundEnd;
  late int _targetScore;
  late bool _targetExact;
  late int _maxLaps;
  late String _horseWord;
  late int _survivalLives;
  late bool _survivalIncreasing;
  late SurvivalLivesStyle _survivalLivesStyle;
  late SurvivalPutting _survivalPutting;
  late GauntletRoute _gauntletRoute;
  late GauntletMiss _gauntletAfterMiss;
  late int _gauntletMaxAttempts;
  late bool _gauntletLadder;
  late int _gauntletMakes;
  late StationOrder _stationOrder;
  late int _byMakesAttempts;
  late TimeMode _timeMode;
  late int _missPenalty;
  late bool _scoreTiesOnTime;
  late int _timeLimitSeconds;
  late int _rounds;
  late bool _saveToStats;
  late TextEditingController _horseCtrl;
  late TextEditingController _targetCtrl;
  late TextEditingController _roundsCtrl;
  String? _nameError;

  /// Standard distances are shown in the editing admin's own unit setting.
  /// The stored value is an index, so players see their own unit.
  List<String> _standardDistances(BuildContext context) {
    final bool meters = context.select<SettingsProvider, bool>(
      (s) => s.units == 'Meter',
    );
    return meters ? widget.meterDistances : widget.feetDistances;
  }

  @override
  void initState() {
    super.initState();
    _stations = _normalizeKeys(
      List<StationDef>.from(widget.initialConfig.stations),
    );
    _nameCtrl = TextEditingController(text: widget.initialConfig.name.trim());
    _distanceUnit =
        widget.initialConfig.distanceUnit.toLowerCase().startsWith('m')
        ? 'meter'
        : 'feet';
    _distanceMode = widget.initialConfig.distanceMode;
    _roundEnd = widget.initialConfig.roundEnd;
    _targetScore = widget.initialConfig.targetScore;
    _targetExact = widget.initialConfig.targetExact;
    _maxLaps = widget.initialConfig.maxLaps;
    _horseWord = widget.initialConfig.horseWord;
    _survivalLives = widget.initialConfig.survivalLives;
    _survivalIncreasing = widget.initialConfig.survivalIncreasing;
    _survivalLivesStyle = widget.initialConfig.survivalLivesStyle;
    _survivalPutting = widget.initialConfig.survivalPutting;
    _gauntletRoute = widget.initialConfig.gauntletRoute;
    _gauntletAfterMiss = widget.initialConfig.gauntletAfterMiss;
    _gauntletMaxAttempts = widget.initialConfig.gauntletMaxAttempts;
    _gauntletLadder = widget.initialConfig.gauntletLadder;
    _gauntletMakes = widget.initialConfig.gauntletMakesToAdvance;
    _stationOrder = widget.initialConfig.stationOrder;
    _byMakesAttempts = widget.initialConfig.byMakesAttempts;
    _timeMode = widget.initialConfig.timeMode;
    _missPenalty = widget.initialConfig.missPenaltySeconds;
    _scoreTiesOnTime = widget.initialConfig.scoreTiesOnTime;
    _timeLimitSeconds = widget.initialConfig.timeLimitSeconds;
    _saveToStats = widget.initialConfig.saveToStats;
    if (_puttingHidden) _syncLosePuttsStation();
    _horseCtrl = TextEditingController(text: _horseWord);
    _targetCtrl = TextEditingController(text: '$_targetScore');
    _rounds = widget.initialConfig.rounds;
    _roundsCtrl = TextEditingController(text: '$_rounds');
  }

  @override
  void didUpdateWidget(covariant StationsEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialConfig != widget.initialConfig ||
        oldWidget.meterDistances.length != widget.meterDistances.length ||
        oldWidget.feetDistances.length != widget.feetDistances.length) {
      // Do not coerce distanceIndex anymore; allow out-of-range to persist (will render as "Not defined" in UI if needed)
      setState(() {
        _stations = _normalizeKeys(
          List<StationDef>.from(widget.initialConfig.stations),
        );
        _distanceUnit =
            widget.initialConfig.distanceUnit.toLowerCase().startsWith('m')
            ? 'meter'
            : 'feet';
        _distanceMode = widget.initialConfig.distanceMode;
        _roundEnd = widget.initialConfig.roundEnd;
        // Our own edits come back here too. Only rewrite the text fields
        // when the value changed from outside, so a field can be emptied
        // before typing a new value without the old one popping back.
        if (widget.initialConfig.targetScore != _targetScore) {
          _targetCtrl.text = '${widget.initialConfig.targetScore}';
        }
        if (widget.initialConfig.horseWord != _horseWord) {
          _horseCtrl.text = widget.initialConfig.horseWord;
        }
        if (widget.initialConfig.rounds != _rounds) {
          _roundsCtrl.text = '${widget.initialConfig.rounds}';
        }
        _rounds = widget.initialConfig.rounds;
        _targetScore = widget.initialConfig.targetScore;
        _targetExact = widget.initialConfig.targetExact;
        _maxLaps = widget.initialConfig.maxLaps;
        _horseWord = widget.initialConfig.horseWord;
        _survivalLives = widget.initialConfig.survivalLives;
        _survivalIncreasing = widget.initialConfig.survivalIncreasing;
        _survivalLivesStyle = widget.initialConfig.survivalLivesStyle;
        _survivalPutting = widget.initialConfig.survivalPutting;
        _gauntletRoute = widget.initialConfig.gauntletRoute;
        _gauntletAfterMiss = widget.initialConfig.gauntletAfterMiss;
        _gauntletMaxAttempts = widget.initialConfig.gauntletMaxAttempts;
        _gauntletLadder = widget.initialConfig.gauntletLadder;
        _gauntletMakes = widget.initialConfig.gauntletMakesToAdvance;
        _stationOrder = widget.initialConfig.stationOrder;
        _byMakesAttempts = widget.initialConfig.byMakesAttempts;
        _timeMode = widget.initialConfig.timeMode;
        _missPenalty = widget.initialConfig.missPenaltySeconds;
        _scoreTiesOnTime = widget.initialConfig.scoreTiesOnTime;
        _timeLimitSeconds = widget.initialConfig.timeLimitSeconds;
        _saveToStats = widget.initialConfig.saveToStats;
      });
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _targetCtrl.dispose();
    _roundsCtrl.dispose();
    _horseCtrl.dispose();
    super.dispose();
  }

  /// Ensure keys follow S1..Sn (unique, position-based).
  List<StationDef> _normalizeKeys(List<StationDef> src) {
    return List<StationDef>.generate(
      src.length,
      (i) => src[i].copyWith(key: 'S${i + 1}'),
      growable: false,
    );
  }

  /// Emits the latest config to the parent, always, even if there are validation errors.
  void _emit() {
    final rawName = _nameCtrl.text.trim();
    final lc = rawName.toLowerCase();
    final originalLc = widget.initialConfig.name.toLowerCase();

    // Build cfg with latest edits first
    final cfg = FormatConfig(
      id: widget.initialConfig.id,
      name: rawName,
      version: widget.initialConfig.version,
      stations: _stations,
      distanceUnit: _distanceUnit,
      distanceMode: _distanceMode,
      roundEnd: _roundEnd,
      targetScore: _targetScore,
      targetExact: _targetExact,
      maxLaps: _maxLaps,
      horseWord: _horseWord,
      survivalLives: _survivalLives,
      survivalIncreasing: _survivalIncreasing,
      survivalLivesStyle: _survivalLivesStyle,
      survivalPutting: _survivalPutting,
      gauntletRoute: _gauntletRoute,
      gauntletAfterMiss: _gauntletAfterMiss,
      gauntletMaxAttempts: _gauntletMaxAttempts,
      // Only a Gauntlet builds its stations as a ladder.
      gauntletLadder: _gauntlet && _gauntletLadder,
      gauntletMakesToAdvance: _gauntletMakes,
      stationOrder: _stationOrder,
      byMakesAttempts: _byMakesAttempts,
      timeMode: _timeMode,
      missPenaltySeconds: _missPenalty,
      scoreTiesOnTime: _scoreTiesOnTime,
      // Only Score in order plays to a time limit.
      timeLimitSeconds: _timeLimitOn ? _timeLimitSeconds : 0,
      rounds: _rounds,
      saveToStats: _saveToStats,
    ).normalizedForDistanceMode();

    // Name problems are shown inline under the name field. Station-level
    // problems are reported by the parent when the user applies or saves.
    String? nameErr;
    if (rawName.isEmpty) {
      nameErr = 'Format name is required';
    } else if (widget.existingNames.contains(lc) && lc != originalLc) {
      nameErr = 'Format name already exists';
    }
    if (nameErr != _nameError) {
      setState(() => _nameError = nameErr);
    }

    // Always emit latest cfg so parent holds current name even if invalid
    widget.onChanged(cfg);
  }

  bool get _anyDistanceSet => _stations.any(
    (s) =>
        (s.distanceIndex ?? -1) >= 0 ||
        (s.customDistance ?? '').trim().isNotEmpty,
  );

  Future<bool> _confirm(String title, String message) async {
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: AppText.heading2(title),
            content: AppText.body(message),
            actions: [
              AppButton.text(
                label: 'Cancel',
                onPressed: () => Navigator.of(ctx).pop(false),
              ),
              AppButton.primary(
                label: 'Continue',
                onPressed: () => Navigator.of(ctx).pop(true),
              ),
            ],
          ),
        ) ??
        false;
  }

  /// Switching mode clears every station's distance. Values from one mode
  /// mean nothing in another, and custom values are never converted.
  Future<void> _changeDistanceMode(StationDistanceMode next) async {
    if (next == _distanceMode) return;
    if (_anyDistanceSet) {
      final ok = await _confirm(
        'Switch to ${next.label.toLowerCase()} distances?',
        'This clears the distance on every station.',
      );
      if (!ok || !mounted) return;
    }
    setState(() {
      _distanceMode = next;
      _stations = [
        for (final s in _stations)
          s.copyWith(distanceIndex: -1, customDistance: null),
      ];
      // A ladder starts again from the new kind of distance.
      if (_ladderOn) _setLadder(fresh: true);
    });
    _emit();
  }

  Future<void> _changeCustomUnit(String next) async {
    if (next == _distanceUnit) return;
    if (_anyDistanceSet) {
      final ok = await _confirm(
        'Change unit to ${next == 'meter' ? 'meters' : 'feet'}?',
        'Distances keep their numbers and are not converted. '
            'Check each station after switching.',
      );
      if (!ok || !mounted) return;
    }
    setState(() {
      _distanceUnit = next;
      if (_ladderOn) _setLadder(fresh: true);
    });
    _emit();
  }

  String _distanceModeHelp() => switch (_distanceMode) {
    StationDistanceMode.none => 'Stations have no distance.',
    StationDistanceMode.standard =>
      'Pick from the standard distance list. Each player sees distances in '
          'their own unit setting.',
    StationDistanceMode.custom =>
      'Type any distance. Everyone sees it in the unit you choose here, '
          'never converted.',
  };

  String _winConditionHelp() =>
      widget.personalGame ? _personalHelp() : _eventHelp();

  /// How often the stations are played in a player's own game.
  String get _allStations => _rounds <= 1
      ? 'every station once'
      : 'through all the stations $_rounds times';

  /// What the win condition means when playing alone.
  String _personalHelp() => switch (_roundEnd) {
    RoundEnd.allStations when _byMakes =>
      'You start on the last station. Your makes pick the next one: none '
          'sends you to station 1, and each make is one station further. '
          'Get as many points as you can.',
    RoundEnd.allStations when _timeLimitOn =>
      'Get as many points as you can in '
          '${FormatConfig.timeLimitLabel(_timeLimitSeconds)}. The station you '
          'are putting at when the time runs out still counts.',
    RoundEnd.allStations =>
      'Play $_allStations and get as many points as you can.',
    RoundEnd.targetScore =>
      'Repeat the stations until you reach the target score, in as few '
          'stations as you can.',
    RoundEnd.survival =>
      'Every miss costs a life. Repeat the stations and stay in as long as '
          'you can. Station points and bonuses do not apply.',
    RoundEnd.time =>
      'Play $_allStations, as fast as you can. Every miss adds time. '
          'Station points and bonuses do not apply.',
    RoundEnd.gauntlet =>
      'Clear a station to move on to the next. Reach the end with as few '
          'putts as you can. Station points and bonuses do not apply.',
  };

  String _eventHelp() => switch (_roundEnd) {
    RoundEnd.allStations when _byMakes =>
      'Each player on their own, so a group putts from different stations. '
          'Everyone starts on the last station; the makes in an attempt pick '
          'the next: none made sends you to S1, each make one station '
          'further, all made to the last. Stations score their own points '
          'per hit. Most points after the attempts wins.',
    RoundEnd.allStations when _timeLimitOn =>
      'One clock of ${FormatConfig.timeLimitLabel(_timeLimitSeconds)} per '
          'player. Press Start and play the stations in order, starting '
          'again at S1 after the last one, entering the hits as you go. The '
          'clock stops itself when the time runs out: the station you were '
          'putting at still counts (enter its hits, putts released before '
          'the buzzer), nothing after it does. Most points wins. Bonuses '
          "don't apply.",
    RoundEnd.allStations =>
      _scoreTiesOnTime
          ? 'Play every station once, against the clock. Press Start, putt, '
                'enter the hits. Highest score wins; an equal score goes to '
                'the lower time.'
          : 'Play every station once. Highest score wins.',
    RoundEnd.targetScore =>
      'Play the stations in order, starting again at S1 after the last one. '
          'When any player in the event reaches the target score, the round '
          'ends on that station for everyone: all players finish it, and '
          'nothing entered after it counts. Fewest stations to the target '
          'wins; ties go to the higher score.',
    RoundEnd.survival =>
      'Every missed putt costs a life: a letter of the word (HORSE), or '
          'one of your lives. Out of lives and you are out after that '
          'station. Stations repeat from S1 until one player is left, the '
          'winner. Whoever stays in longest ranks higher; out on the same '
          "station, more putts made. One point per hit; station points and "
          "bonuses don't apply.",
    RoundEnd.time =>
      'Every station once, against the clock. Press Start, putt, enter the '
          'hits. Lowest time plus the penalty per missed putt wins; anyone '
          'who doesn\'t finish ranks below everyone who did. The score is '
          "the putts made; station points and bonuses don't apply.",
    RoundEnd.gauntlet =>
      'Clear the stations in order, each player on their own, so a group '
          'putts from different stations. An attempt is the station\'s '
          'putts: make them all (or the makes to advance) to clear it and '
          'move on; a miss can send you back (After a miss). Stations can '
          'be distances or different challenges, each '
          'with its own putts, or a ladder of distances. Fewest putts wins.',
  };

  /// Alone, Survival goes on until the lives are gone unless the player says
  /// otherwise. Laps they picked themselves are kept.
  void _suggestMaxLaps({required RoundEnd from, required RoundEnd to}) {
    if (!widget.personalGame || from == to) return;
    if (to == RoundEnd.survival && _maxLaps == FormatConfig.defaultMaxLaps) {
      _maxLaps = FormatConfig.unlimitedLaps;
    } else if (from == RoundEnd.survival &&
        _maxLaps == FormatConfig.unlimitedLaps) {
      _maxLaps = FormatConfig.defaultMaxLaps;
    }
  }

  Widget _maxLapsPicker(bool locked) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      AppText.bodySmall('Max laps', fontWeight: FontWeight.bold),
      const HorizontalGap.small(),
      DropdownButton<int>(
        value: _maxLaps,
        underline: const SizedBox.shrink(),
        items: [
          for (final int n in FormatConfig.maxLapChoices)
            DropdownMenuItem(
              value: n,
              child: AppText.body(
                n == FormatConfig.unlimitedLaps ? 'No limit' : '$n',
              ),
            ),
        ],
        onChanged: locked
            ? null
            : (v) {
                if (v == null) return;
                setState(() => _maxLaps = v);
                _emit();
              },
      ),
    ],
  );

  Widget _buildRoundEndSection(bool locked) {
    final bool target = _roundEnd == RoundEnd.targetScore;
    final bool survival = _roundEnd == RoundEnd.survival;
    final String lapWord = _maxLaps == 1 ? 'lap' : 'laps';
    final bool noLimit = _maxLaps == FormatConfig.unlimitedLaps;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppText.bodySmall('Win condition', fontWeight: FontWeight.bold),
        const VerticalGap.tiny(),
        DropdownButtonFormField<RoundEnd>(
          // Keyed so a template switch shows its own condition.
          key: ValueKey('win_${_roundEnd.name}'),
          initialValue: _roundEnd,
          isExpanded: true,
          decoration: const InputDecoration(border: OutlineInputBorder()),
          items: [
            for (final RoundEnd r in RoundEnd.values)
              DropdownMenuItem(value: r, child: AppText.body(r.label)),
          ],
          onChanged: locked || widget.winConditionLocked
              ? null
              : (r) {
                  if (r == null) return;
                  setState(() {
                    _suggestMaxLaps(from: _roundEnd, to: r);
                    _roundEnd = r;
                    _syncLosePuttsStation();
                    _syncByMakesStations();
                    _syncOpenDistances();
                  });
                  _emit();
                },
        ),
        const VerticalGap.tiny(),
        AppText.bodySmall(
          widget.winConditionLocked
              ? 'The win condition is the same for every round, so it '
                    'can\'t change for one of them. ${_winConditionHelp()}'
              : _winConditionHelp(),
          color: context.appColors.textMuted,
        ),
        if (_roundEnd == RoundEnd.allStations) _buildStationOrder(locked),
        if (_roundEnd == RoundEnd.allStations && !_byMakes)
          _buildTimeLimit(locked),
        // Alone there is no equal score to settle.
        if (!widget.personalGame &&
            _roundEnd == RoundEnd.allStations &&
            !_byMakes &&
            !_timeLimitOn)
          SwitchListTile.adaptive(
            activeTrackColor: context.appColors.secondary,
            contentPadding: EdgeInsets.zero,
            title: AppText.body('Settle equal score on time'),
            subtitle: AppText.bodySmall(
              _scoreTiesOnTime
                  ? 'Rounds are timed as in Time mode, without a miss '
                        'penalty. Ranked on score, then the lower time.'
                  : 'Off: an equal score stays equal.',
              color: context.appColors.textMuted,
            ),
            value: _scoreTiesOnTime,
            onChanged: locked
                ? null
                : (on) {
                    setState(() => _scoreTiesOnTime = on);
                    _emit();
                  },
          ),
        if (_roundEnd == RoundEnd.time ||
            (!widget.personalGame &&
                _roundEnd == RoundEnd.allStations &&
                !_byMakes &&
                !_timeLimitOn &&
                _scoreTiesOnTime)) ...[
          const VerticalGap.small(),
          AppText.bodySmall('Clock', fontWeight: FontWeight.bold),
          const VerticalGap.tiny(),
          ThemedToggle<TimeMode>(
            values: TimeMode.values,
            selected: _timeMode,
            labelFor: (m) => m.label,
            onChanged: locked
                ? null
                : (m) {
                    setState(() => _timeMode = m);
                    _emit();
                  },
          ),
          const VerticalGap.tiny(),
          AppText.bodySmall(
            _timeMode == TimeMode.continuous
                ? 'One clock from the first Start to the last station, '
                      'where the player presses Stop and then enters the '
                      'score.'
                      '${widget.personalGame ? '' : ' The time is fixed when the round is saved. Each '
                                'player plays every station in one go: '
                                'after a score, they move straight on to their next '
                                'station.'}'
                : 'Each station gets its own clock: press Start, putt, '
                      'press Stop, then enter the hits.',
            color: context.appColors.textMuted,
          ),
          if (_roundEnd == RoundEnd.time) ...[
            const VerticalGap.small(),
            Row(
              children: [
                Expanded(
                  child: AppText.bodySmall(
                    'Penalty per missed putt',
                    fontWeight: FontWeight.bold,
                  ),
                ),
                DropdownButton<int>(
                  value: _missPenalty,
                  underline: const SizedBox.shrink(),
                  items: [
                    for (final int sec in FormatConfig.missPenaltyChoices)
                      DropdownMenuItem(
                        value: sec,
                        child: AppText.body(sec == 0 ? 'None' : '+$sec s'),
                      ),
                  ],
                  onChanged: locked
                      ? null
                      : (v) {
                          if (v == null) return;
                          setState(() => _missPenalty = v);
                          _emit();
                        },
                ),
              ],
            ),
          ],
        ],
        if (_hasRounds) _buildRounds(locked),
        if (survival) ...[
          const VerticalGap.small(),
          AppText.bodySmall('Lives as', fontWeight: FontWeight.bold),
          const VerticalGap.tiny(),
          ThemedToggle<SurvivalLivesStyle>(
            values: SurvivalLivesStyle.values,
            selected: _survivalLivesStyle,
            labelFor: (v) => v.label,
            onChanged: locked
                ? null
                : (v) {
                    setState(() {
                      _survivalLivesStyle = v;
                      _syncLosePuttsStation();
                    });
                    _emit();
                  },
          ),
          const VerticalGap.small(),
          Row(
            children: [
              if (_survivalLivesStyle == SurvivalLivesStyle.word)
                Expanded(child: _horseWordField(locked))
              else ...[
                AppText.bodySmall('Lives', fontWeight: FontWeight.bold),
                const HorizontalGap.small(),
                DropdownButton<int>(
                  value: _survivalLives,
                  underline: const SizedBox.shrink(),
                  items: [
                    for (
                      int n = FormatConfig.minSurvivalLives;
                      n <= FormatConfig.maxSurvivalLives;
                      n++
                    )
                      DropdownMenuItem(value: n, child: AppText.body('$n')),
                  ],
                  onChanged: locked
                      ? null
                      : (v) {
                          if (v == null) return;
                          setState(() {
                            _survivalLives = v;
                            _syncLosePuttsStation();
                          });
                          _emit();
                        },
                ),
                const Spacer(),
              ],
              const HorizontalGap.medium(),
              _maxLapsPicker(locked),
            ],
          ),
          if (!_puttingHidden) ...[
            const VerticalGap.small(),
            AppText.bodySmall('Putting', fontWeight: FontWeight.bold),
            const VerticalGap.tiny(),
            DropdownButtonFormField<SurvivalPutting>(
              key: ValueKey('putting_${_survivalPutting.name}'),
              initialValue: _survivalPutting,
              isExpanded: true,
              decoration: const InputDecoration(border: OutlineInputBorder()),
              items: [
                for (final SurvivalPutting v in SurvivalPutting.values)
                  DropdownMenuItem(value: v, child: AppText.body(v.label)),
              ],
              onChanged: locked
                  ? null
                  : (v) {
                      if (v != null) _setSurvivalPutting(v);
                    },
            ),
            const VerticalGap.tiny(),
            AppText.bodySmall(
              _survivalPuttingHelp(),
              color: context.appColors.textMuted,
            ),
          ],
          SwitchListTile.adaptive(
            activeTrackColor: context.appColors.secondary,
            contentPadding: EdgeInsets.zero,
            title: AppText.body('Increasing distance'),
            subtitle: AppText.bodySmall(
              _survivalIncreasing
                  ? 'One station, S1, from its starting distance. Each time '
                        'it is played again the distance steps up: one '
                        'standard distance, 1 m or 3 ft.'
                  : 'Off: the stations keep their own distances.',
              color: context.appColors.textMuted,
            ),
            value: _survivalIncreasing,
            onChanged: locked ? null : _setSurvivalIncreasing,
          ),
        ],
        if (target) ...[
          const VerticalGap.small(),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _targetCtrl,
                  enabled: !locked,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(3),
                  ],
                  decoration: InputDecoration(
                    labelText: 'Target score',
                    suffixText: 'pts',
                    errorText:
                        int.tryParse(_targetCtrl.text) == null ||
                            int.parse(_targetCtrl.text) <
                                FormatConfig.minTargetScore
                        ? 'Enter a target'
                        : null,
                  ),
                  onChanged: (txt) {
                    final int? v = int.tryParse(txt);
                    setState(() {
                      if (v != null && v >= FormatConfig.minTargetScore) {
                        _targetScore = v;
                      }
                    });
                    _emit();
                  },
                ),
              ),
              const HorizontalGap.medium(),
              _maxLapsPicker(locked),
            ],
          ),
          const VerticalGap.tiny(),
          AppText.bodySmall(
            widget.personalGame
                ? (noLimit
                      ? 'No lap limit: play until you reach the target.'
                      : 'After $_maxLaps $lapWord the round ends, also short '
                            'of the target.')
                : noLimit
                ? 'No lap limit: the stations repeat until someone reaches '
                      'the target.'
                : 'After $_maxLaps $lapWord the round ends. Players short of '
                      'the target rank below everyone who reached it, by score.',
            color: context.appColors.textMuted,
          ),
          SwitchListTile.adaptive(
            activeTrackColor: context.appColors.secondary,
            contentPadding: EdgeInsets.zero,
            title: AppText.body('Exact score'),
            subtitle: AppText.bodySmall(
              _targetExact
                  ? 'Hit $_targetScore exactly. Close to it, the putts drop to '
                        'what can still reach it (3 left at 1 point a hit is '
                        '3 putts). Going past it scores 0 for that station.'
                  : widget.personalGame
                  ? 'Off: reaching $_targetScore or more is enough.'
                  : 'Off: reaching $_targetScore or more wins.',
              color: context.appColors.textMuted,
            ),
            value: _targetExact,
            onChanged: locked
                ? null
                : (on) {
                    setState(() => _targetExact = on);
                    _emit();
                  },
          ),
        ],
        if (_gauntlet) ...[
          SwitchListTile.adaptive(
            activeTrackColor: context.appColors.secondary,
            contentPadding: EdgeInsets.zero,
            title: AppText.body('Ladder'),
            subtitle: AppText.bodySmall(
              'Set the first and last distance instead of each station: one '
              'station per distance in between.',
            ),
            value: _gauntletLadder,
            onChanged: locked ? null : _toggleLadder,
          ),
          if (_gauntletLadder) _buildLadderSection(locked),
          const VerticalGap.small(),
          AppText.bodySmall('Route', fontWeight: FontWeight.bold),
          const VerticalGap.tiny(),
          ThemedToggle<GauntletRoute>(
            values: GauntletRoute.values,
            selected: _gauntletRoute,
            labelFor: (r) => r.label,
            onChanged: locked
                ? null
                : (r) {
                    setState(() => _gauntletRoute = r);
                    _emit();
                  },
          ),
          const VerticalGap.tiny(),
          AppText.bodySmall(
            _gauntletRoute == GauntletRoute.oneWay
                ? 'Clear S1 to the last station; clearing the last one '
                      'finishes.'
                : 'Up to the last station and back down; clearing S1 on '
                      'the way down finishes.',
            color: context.appColors.textMuted,
          ),
          _buildMakesToAdvance(locked),
          const VerticalGap.small(),
          AppText.bodySmall('After a miss', fontWeight: FontWeight.bold),
          DropdownButton<GauntletMiss>(
            value: _gauntletAfterMiss,
            isExpanded: true,
            underline: const SizedBox.shrink(),
            items: [
              for (final GauntletMiss m in GauntletMiss.values)
                DropdownMenuItem(value: m, child: AppText.body(m.label)),
            ],
            onChanged: locked
                ? null
                : (m) {
                    if (m == null) return;
                    setState(() => _gauntletAfterMiss = m);
                    _emit();
                  },
          ),
          AppText.bodySmall(switch (_gauntletAfterMiss) {
            GauntletMiss.tryAgain =>
              'Not cleared: stay on the station and try again.',
            GauntletMiss.backOne =>
              'None made: back one station. Some made but not enough: '
                  'stay.',
            GauntletMiss.backToStart =>
              'None made: back to S1 and the whole route again. One made: '
                  'back one station. More, but not enough: stay.',
          }, color: context.appColors.textMuted),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppText.bodySmall('Max attempts', fontWeight: FontWeight.bold),
              const HorizontalGap.small(),
              DropdownButton<int>(
                value: _gauntletMaxAttempts,
                underline: const SizedBox.shrink(),
                items: [
                  for (final int n in FormatConfig.gauntletAttemptChoices)
                    DropdownMenuItem(value: n, child: AppText.body('$n')),
                ],
                onChanged: locked
                    ? null
                    : (v) {
                        if (v == null) return;
                        setState(() => _gauntletMaxAttempts = v);
                        _emit();
                      },
              ),
            ],
          ),
          AppText.bodySmall(
            widget.personalGame
                ? 'The round ends after $_gauntletMaxAttempts attempts if you '
                      'are not through.'
                : 'A player not through after $_gauntletMaxAttempts attempts '
                      'is out of the Gauntlet, ranked by how far they got, '
                      'then fewest putts.',
            color: context.appColors.textMuted,
          ),
          if (_gauntletRoute == GauntletRoute.thereAndBack &&
              _stations.length < 2) ...[
            const VerticalGap.tiny(),
            AppText.bodySmall(
              'There and back needs at least two stations.',
              color: context.appColors.error,
            ),
          ],
        ],
        if (survival) ...[
          const VerticalGap.tiny(),
          AppText.bodySmall(
            widget.personalGame
                ? (noLimit
                      ? 'No lap limit: play until you are out of lives.'
                      : 'After $_maxLaps $lapWord the round ends, also with '
                            'lives left.')
                : noLimit
                ? 'No lap limit: play goes on until one player is left.'
                : 'After $_maxLaps $lapWord the round ends with everyone still '
                      'in ranked by fewest misses, then most putts made.',
            color: context.appColors.textMuted,
          ),
        ],
      ],
    );
  }

  bool get _forceOneStation =>
      _roundEnd == RoundEnd.survival &&
      (_survivalIncreasing || _survivalPutting == SurvivalPutting.losePutts);

  /// With one life the first miss ends a personal game, so it makes no
  /// difference how the putting is done. [CustomGame.simplified] sets it.
  bool get _puttingHidden =>
      widget.personalGame &&
      _roundEnd == RoundEnd.survival &&
      _editorLives == 1;

  bool get _losePutts =>
      _roundEnd == RoundEnd.survival &&
      _survivalPutting == SurvivalPutting.losePutts;

  /// Lives as the editor has them: the word's letters, or the count.
  int get _editorLives => _survivalLivesStyle == SurvivalLivesStyle.word
      ? math.max(1, _horseWord.length)
      : _survivalLives;

  String _survivalPuttingHelp() => switch (_survivalPutting) {
    SurvivalPutting.fixedPutts =>
      "Each station's putts, once each. Every miss costs a life.",
    SurvivalPutting.makeAll =>
      'Keep putting until all the station\'s putts are made. Every miss on '
          'the way costs a life; the misses are entered.',
    SurvivalPutting.losePutts =>
      'One station. Players start with one putt per life and putt them all; '
          'the putts they miss are gone at the next station. Out of putts is '
          'out.',
  };

  bool get _gauntlet => _roundEnd == RoundEnd.gauntlet;

  /// Score in order with a time limit.
  bool get _timeLimitOn =>
      _roundEnd == RoundEnd.allStations && !_byMakes && _timeLimitSeconds > 0;

  /// Own games only: a round of an event is set up in the event.
  bool get _hasRounds =>
      widget.personalGame &&
      (_roundEnd == RoundEnd.time ||
          (_roundEnd == RoundEnd.allStations && !_byMakes && !_timeLimitOn));

  /// Score in order and Time: how many times to play all the stations.
  Widget _buildRounds(bool locked) {
    final int typed = int.tryParse(_roundsCtrl.text) ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const VerticalGap.small(),
        TextField(
          controller: _roundsCtrl,
          enabled: !locked,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(2),
          ],
          decoration: InputDecoration(
            labelText: 'Rounds',
            helperText: 'Times to play through all the stations.',
            errorText: typed < 1 ? 'Enter 1 or more rounds' : null,
          ),
          onChanged: (txt) {
            final int v = int.tryParse(txt) ?? 0;
            // Kept when it isn't valid too, so the game can't be saved with a
            // number that is no longer in the field.
            setState(() => _rounds = v);
            _emit();
          },
        ),
      ],
    );
  }

  /// Score in order: the time limit switch and its length.
  Widget _buildTimeLimit(bool locked) {
    final bool on = _timeLimitSeconds > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile.adaptive(
          activeTrackColor: context.appColors.secondary,
          contentPadding: EdgeInsets.zero,
          title: AppText.body('Time limit'),
          subtitle: AppText.bodySmall(
            on
                ? 'Stations repeat until the clock runs out. Putts per '
                      "station is the player's stack of discs."
                : widget.personalGame
                ? 'Off: play the rounds you choose below.'
                : 'Off: every station once.',
            color: context.appColors.textMuted,
          ),
          value: on,
          onChanged: locked
              ? null
              : (v) {
                  setState(
                    () => _timeLimitSeconds = v
                        ? FormatConfig.defaultTimeLimitSeconds
                        : 0,
                  );
                  _emit();
                },
        ),
        if (on)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppText.bodySmall('Time', fontWeight: FontWeight.bold),
              const HorizontalGap.small(),
              DropdownButton<int>(
                value: _timeLimitSeconds,
                underline: const SizedBox.shrink(),
                items: [
                  for (final int sec in FormatConfig.timeLimitChoices)
                    DropdownMenuItem(
                      value: sec,
                      child: AppText.body(FormatConfig.timeLimitLabel(sec)),
                    ),
                ],
                onChanged: locked
                    ? null
                    : (v) {
                        if (v == null) return;
                        setState(() => _timeLimitSeconds = v);
                        _emit();
                      },
              ),
            ],
          ),
      ],
    );
  }

  /// Score by makes: the makes in an attempt pick the next station.
  bool get _byMakes =>
      _roundEnd == RoundEnd.allStations &&
      _stationOrder == StationOrder.byMakes;

  /// By makes: every station the same [putts], one station per number of
  /// makes (putts + 1). Keeps the stations there are, adds or drops at
  /// the end.
  void _syncByMakesStations({int? putts}) {
    if (!_byMakes) return;
    final int p = (putts ?? (_stations.isEmpty ? 5 : _stations.first.putts))
        .clamp(1, StationDef.maxPutts);
    final List<StationDef> next = [
      for (final StationDef st in _stations.take(p + 1)) st.copyWith(putts: p),
    ];
    while (next.length < p + 1) {
      next.add(
        next.isEmpty
            ? StationDef.blank.copyWith(putts: p)
            : _stationAfter(next.last).copyWith(putts: p),
      );
    }
    _stations = _normalizeKeys(next);
  }

  /// JYLY as a Score by makes setup: 5 putts, six standard distances from
  /// [first] m, each worth its distance in meters in points per hit (as in
  /// the JYLY game, whatever the player's unit), 20 attempts. The standard
  /// list starts at 4 m, one meter a step.
  Future<void> _applyJyly({required int first}) async {
    if (_anyDistanceSet) {
      final ok = await _confirm(
        'Set up JYLY?',
        'This replaces the stations with the standard distances $first to '
            '${first + 5} m, 5 putts each, worth $first to ${first + 5} '
            'points per hit.',
      );
      if (!ok || !mounted) return;
    }
    setState(() {
      _stationOrder = StationOrder.byMakes;
      _distanceMode = StationDistanceMode.standard;
      _byMakesAttempts = FormatConfig.defaultByMakesAttempts;
      _stations = [
        for (int i = 0; i < 6; i++)
          StationDef(
            key: 'S${i + 1}',
            putts: 5,
            distanceIndex: first - 4 + i,
            weight: first + i,
          ),
      ];
    });
    _emit();
  }

  /// Score: in order, or by makes with its putts, attempts and JYLY setups.
  Widget _buildStationOrder(bool locked) {
    final bool fixed = locked || widget.structureLocked;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const VerticalGap.small(),
        AppText.bodySmall('Station order', fontWeight: FontWeight.bold),
        const VerticalGap.tiny(),
        ThemedToggle<StationOrder>(
          values: StationOrder.values,
          selected: _stationOrder,
          labelFor: (o) => o.label,
          onChanged: fixed
              ? null
              : (o) {
                  setState(() {
                    _stationOrder = o;
                    _syncByMakesStations();
                  });
                  _emit();
                },
        ),
        const VerticalGap.tiny(),
        AppText.bodySmall(
          _byMakes
              ? 'Your makes pick your next station. One station per number '
                    'of makes: S1 for none, S${_stations.length} for all.'
              : widget.personalGame
              ? 'The stations in order.'
              : 'Every station once, in order, the group together.',
          color: context.appColors.textMuted,
        ),
        if (_byMakes) ...[
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppText.bodySmall(
                'Putts per attempt',
                fontWeight: FontWeight.bold,
              ),
              const HorizontalGap.small(),
              DropdownButton<int>(
                value: _stations.isEmpty ? 5 : _stations.first.putts,
                underline: const SizedBox.shrink(),
                items: [
                  for (int n = 1; n <= StationDef.maxPutts; n++)
                    DropdownMenuItem(value: n, child: AppText.body('$n')),
                ],
                onChanged: fixed
                    ? null
                    : (v) {
                        if (v == null) return;
                        setState(() => _syncByMakesStations(putts: v));
                        _emit();
                      },
              ),
              const HorizontalGap.medium(),
              AppText.bodySmall('Attempts', fontWeight: FontWeight.bold),
              const HorizontalGap.small(),
              DropdownButton<int>(
                value: _byMakesAttempts,
                underline: const SizedBox.shrink(),
                items: [
                  for (final int n in FormatConfig.byMakesAttemptChoices)
                    DropdownMenuItem(value: n, child: AppText.body('$n')),
                ],
                onChanged: locked
                    ? null
                    : (v) {
                        if (v == null) return;
                        setState(() => _byMakesAttempts = v);
                        _emit();
                      },
              ),
            ],
          ),
          const VerticalGap.tiny(),
          AppText.bodySmall('Set up JYLY', fontWeight: FontWeight.bold),
          const VerticalGap.tiny(),
          Row(
            children: [
              Expanded(
                child: AppButton.outlined(
                  label: 'Normal 5-10 m',
                  onPressed: fixed ? null : () => _applyJyly(first: 5),
                ),
              ),
              const HorizontalGap.small(),
              Expanded(
                child: AppButton.outlined(
                  label: 'Long 10-15 m',
                  onPressed: fixed ? null : () => _applyJyly(first: 10),
                ),
              ),
            ],
          ),
          const VerticalGap.tiny(),
          AppText.bodySmall(
            '5 putts, 20 attempts, each station worth its distance in '
            'points per hit. Change anything after.',
            color: context.appColors.textMuted,
          ),
        ],
      ],
    );
  }

  /// Gauntlet stations built as a ladder from a first and last distance.
  bool get _ladderOn =>
      _gauntlet && _gauntletLadder && _distanceMode != StationDistanceMode.none;

  /// Distances a ladder can start or end on: standard indexes, or custom
  /// whole numbers in 1 m or 3 ft steps.
  List<num> get _ladderChoices {
    if (_distanceMode == StationDistanceMode.standard) {
      return [for (int i = 0; i < widget.meterDistances.length; i++) i];
    }
    return _distanceUnit == 'meter'
        ? [for (int m = 1; m <= 30; m++) m]
        : [for (int f = 3; f <= 99; f += 3) f];
  }

  /// [st]'s distance as a ladder value, or null when not set.
  num? _ladderValueOf(StationDef st) {
    if (_distanceMode == StationDistanceMode.standard) {
      final int di = st.distanceIndex ?? -1;
      return di >= 0 ? di : null;
    }
    return num.tryParse((st.customDistance ?? '').trim().replaceAll(',', '.'));
  }

  /// Label for ladder value [v] in the editor's own unit.
  String _ladderLabel(num v, List<String> standardDistances) {
    if (_distanceMode == StationDistanceMode.standard) {
      final int i = v.toInt();
      return i >= 0 && i < standardDistances.length
          ? standardDistances[i]
          : '$v';
    }
    return '$v ${_distanceUnit == 'meter' ? 'm' : 'ft'}';
  }

  /// Rebuilds the stations as a ladder. Keeps the current first and last
  /// distance and putts unless given; [fresh] starts from defaults.
  void _setLadder({num? first, num? last, int? putts, bool fresh = false}) {
    if (_distanceMode == StationDistanceMode.none) return;
    final List<num> choices = _ladderChoices;
    if (choices.isEmpty) return;
    num pick(num? v, num fallback) =>
        (v != null && choices.contains(v)) ? v : fallback;
    final bool standard = _distanceMode == StationDistanceMode.standard;
    final num defFirst = standard ? 0 : (_distanceUnit == 'meter' ? 5 : 15);
    final num defLast = standard
        ? math.min(5, choices.last)
        : (_distanceUnit == 'meter' ? 10 : 30);
    final num a = pick(
      first ??
          (fresh || _stations.isEmpty ? null : _ladderValueOf(_stations.first)),
      defFirst,
    );
    num b = pick(
      last ??
          (fresh || _stations.isEmpty ? null : _ladderValueOf(_stations.last)),
      defLast,
    );
    if (b == a) b = a == choices.last ? choices.first : choices.last;
    final int p = putts ?? (_stations.isEmpty ? 2 : _stations.first.putts);
    _stations = FormatConfig.ladderStations(
      mode: _distanceMode,
      unit: _distanceUnit,
      first: a,
      last: b,
      putts: p,
    );
  }

  /// Makes that clear a station: All, or 1 up to the most putts any
  /// station has. A station with fewer putts needs all of them.
  Widget _buildMakesToAdvance(bool locked) {
    final int most = _stations.isEmpty
        ? 1
        : _stations.map((st) => st.putts).reduce(math.max);
    final int value = _gauntletMakes > most ? 0 : _gauntletMakes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const VerticalGap.small(),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppText.bodySmall('Makes to advance', fontWeight: FontWeight.bold),
            const HorizontalGap.small(),
            DropdownButton<int>(
              value: value,
              underline: const SizedBox.shrink(),
              items: [
                DropdownMenuItem(value: 0, child: AppText.body('All')),
                for (int n = 1; n < most; n++)
                  DropdownMenuItem(value: n, child: AppText.body('$n')),
              ],
              onChanged: locked
                  ? null
                  : (v) {
                      if (v == null) return;
                      setState(() => _gauntletMakes = v);
                      _emit();
                    },
            ),
          ],
        ),
        AppText.bodySmall(
          value == 0
              ? 'Make every putt of an attempt to clear the station.'
              : 'Make $value to clear a station; one with fewer putts '
                    'needs them all.',
          color: context.appColors.textMuted,
        ),
      ],
    );
  }

  void _toggleLadder(bool on) {
    setState(() {
      _gauntletLadder = on;
      if (_ladderOn) _setLadder();
    });
    _emit();
  }

  void _changeLadder({num? first, num? last, int? putts}) {
    setState(() => _setLadder(first: first, last: last, putts: putts));
    _emit();
  }

  Widget _ladderPicker(
    String title,
    num value,
    bool locked,
    List<String> standardDistances,
    ValueChanged<num> onPick,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppText.bodySmall(title, fontWeight: FontWeight.bold),
        DropdownButton<num>(
          value: _ladderChoices.contains(value) ? value : null,
          isExpanded: true,
          underline: const SizedBox.shrink(),
          items: [
            for (final num v in _ladderChoices)
              DropdownMenuItem(
                value: v,
                child: AppText.body(_ladderLabel(v, standardDistances)),
              ),
          ],
          onChanged: locked
              ? null
              : (v) {
                  if (v != null) onPick(v);
                },
        ),
      ],
    );
  }

  /// Ladder settings: first and last distance, and putts per attempt.
  Widget _buildLadderSection(bool locked) {
    final List<String> standardDistances = _standardDistances(context);
    if (_distanceMode == StationDistanceMode.none) {
      return AppText.bodySmall(
        'Pick standard or custom distances above to build a ladder.',
        color: context.appColors.error,
      );
    }
    if (_stations.isEmpty) return const SizedBox.shrink();
    final num first = _ladderValueOf(_stations.first) ?? _ladderChoices.first;
    final num last = _ladderValueOf(_stations.last) ?? _ladderChoices.last;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: _ladderPicker(
                'First distance',
                first,
                locked,
                standardDistances,
                (v) => _changeLadder(first: v),
              ),
            ),
            const HorizontalGap.medium(),
            Expanded(
              child: _ladderPicker(
                'Last distance',
                last,
                locked,
                standardDistances,
                (v) => _changeLadder(last: v),
              ),
            ),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppText.bodySmall('Putts per attempt', fontWeight: FontWeight.bold),
            const HorizontalGap.small(),
            DropdownButton<int>(
              value: _stations.first.putts,
              underline: const SizedBox.shrink(),
              items: [
                for (int n = 1; n <= StationDef.maxPutts; n++)
                  DropdownMenuItem(value: n, child: AppText.body('$n')),
              ],
              onChanged: locked
                  ? null
                  : (v) {
                      if (v != null) _changeLadder(putts: v);
                    },
            ),
          ],
        ),
        AppText.bodySmall(
          '${_stations.length} stations, '
          '${_ladderLabel(first, standardDistances)} to '
          '${_ladderLabel(last, standardDistances)}'
          '${_distanceMode == StationDistanceMode.custom ? ' in ${_distanceUnit == 'meter' ? '1 m' : '3 ft'} steps' : ''}.',
          color: context.appColors.textMuted,
        ),
      ],
    );
  }

  /// Lose missed putts plays one station, S1, starting with one putt per
  /// life: keep its putts in step with the lives.
  void _syncLosePuttsStation() {
    if (_puttingHidden && _losePutts) {
      // Would keep it at one station, with nothing on screen saying why.
      _survivalPutting = SurvivalPutting.makeAll;
      return;
    }
    if (!_losePutts || _stations.isEmpty) return;
    final int lives = math.min(_editorLives, StationDef.maxPutts);
    if (_stations.first.putts != lives) {
      _stations = [_stations.first.copyWith(putts: lives)];
    }
  }

  Future<void> _setSurvivalPutting(SurvivalPutting next) async {
    if (next == SurvivalPutting.losePutts && _stations.length > 1) {
      final ok = await _confirm(
        'Use one station?',
        'Lose missed putts plays S1 only. Stations S2 to '
            'S${_stations.length} will be removed.',
      );
      if (!ok || !mounted) {
        setState(() {}); // Puts the dropdown back.
        return;
      }
    }
    setState(() {
      _survivalPutting = next;
      if (next == SurvivalPutting.losePutts && _stations.length > 1) {
        _stations = _normalizeKeys(_stations.sublist(0, 1));
      }
      _syncLosePuttsStation();
    });
    _emit();
  }

  Widget _horseWordField(bool locked) => TextField(
    controller: _horseCtrl,
    enabled: !locked,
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
          '${_horseCtrl.text.length} '
          '${_horseCtrl.text.length == 1 ? 'life' : 'lives'}'
          ', max ${FormatConfig.maxHorseLetters} letters',
      errorText: _horseCtrl.text.isEmpty ? 'Enter a word' : null,
    ),
    onChanged: (txt) {
      setState(() {
        if (txt.isNotEmpty) {
          _horseWord = FormatConfig.cleanHorseWord(txt);
          _syncLosePuttsStation();
        }
      });
      _emit();
    },
  );

  /// Increasing distance plays one station from a starting distance, so
  /// it keeps only S1 and needs distances on.
  Future<void> _setSurvivalIncreasing(bool on) async {
    if (on && _stations.length > 1) {
      final ok = await _confirm(
        'Use one station?',
        'Increasing distance plays S1 only. Stations S2 to '
            'S${_stations.length} will be removed.',
      );
      if (!ok || !mounted) return;
    }
    setState(() {
      _survivalIncreasing = on;
      if (on) {
        if (_stations.length > 1) {
          _stations = _normalizeKeys(_stations.sublist(0, 1));
        }
        if (_distanceMode == StationDistanceMode.none) {
          _distanceMode = StationDistanceMode.standard;
        }
      }
      _syncOpenDistances();
    });
    _emit();
  }

  /// Whether a station's distance can be left open until it is played: drawn
  /// at random or chosen by the player.
  bool get _canBeOpen => widget.personalGame && !_increasingOn;

  bool get _increasingOn =>
      _roundEnd == RoundEnd.survival && _survivalIncreasing;

  /// Increasing distance steps up from a set one, so an open one is closed. A
  /// random one becomes its shortest.
  void _syncOpenDistances() {
    if (!_increasingOn) return;
    _stations = [
      for (final s in _stations)
        s.copyWith(maxDistanceIndex: null, choosesDistance: false),
    ];
  }

  Widget _buildDistanceModeSection(bool locked) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppText.bodySmall('Distances', fontWeight: FontWeight.bold),
        const VerticalGap.tiny(),
        ThemedToggle<StationDistanceMode>(
          // Increasing distance needs a starting distance.
          values: _forceOneStation
              ? [
                  for (final m in StationDistanceMode.values)
                    if (m != StationDistanceMode.none) m,
                ]
              : StationDistanceMode.values,
          selected: _distanceMode,
          labelFor: (m) => m.label,
          onChanged: locked ? null : _changeDistanceMode,
        ),
        const VerticalGap.tiny(),
        AppText.bodySmall(
          _distanceModeHelp(),
          color: context.appColors.textMuted,
        ),
        if (_distanceMode == StationDistanceMode.custom) ...[
          const VerticalGap.small(),
          AppText.bodySmall('Unit', fontWeight: FontWeight.bold),
          const VerticalGap.tiny(),
          ThemedToggle<String>(
            values: const ['meter', 'feet'],
            selected: _distanceUnit,
            labelFor: (u) => u == 'meter' ? 'Meters (m)' : 'Feet (ft)',
            onChanged: locked ? null : _changeCustomUnit,
          ),
        ],
      ],
    );
  }

  /// Every station has a distance from the standard list, which personal
  /// statistics need (see [FormatConfig.canSaveToStats]).
  bool get _allStandardDistances =>
      _distanceMode == StationDistanceMode.standard &&
      _stations.isNotEmpty &&
      _stations.every((s) {
        final int di = s.distanceIndex ?? -1;
        return di >= 0 && di < FormatConfig.standardDistanceCount;
      });

  /// Whether rounds go into the players' own statistics. Can only be turned
  /// on with a standard distance on every station. If one goes missing
  /// afterwards it stays on and says so, and the format can't be applied
  /// until it is fixed or turned off.
  Widget _buildSaveToStats(bool locked) {
    final bool allowed = _allStandardDistances;
    return SwitchListTile.adaptive(
      key: const ValueKey('save_to_stats'),
      activeTrackColor: context.appColors.secondary,
      contentPadding: EdgeInsets.zero,
      title: AppText.body('Save rounds to player statistics'),
      subtitle: AppText.bodySmall(
        !allowed
            ? 'Needs a standard distance on every station.'
            : _saveToStats
            ? "Each player's round is saved to their own statistics when the "
                  'round or bracket match is saved.'
            : 'Off: rounds only count in the event.',
        color: _saveToStats && !allowed
            ? context.appColors.error
            : context.appColors.textMuted,
      ),
      value: _saveToStats,
      onChanged: locked || (!allowed && !_saveToStats)
          ? null
          : (on) {
              setState(() => _saveToStats = on);
              _emit();
            },
    );
  }

  /// A new station after [last], scored the same way since neighbours usually
  /// are. By makes in a personal game also copies the rest, one distance
  /// further out. Open ones stay the same.
  StationDef _stationAfter(StationDef last) => widget.personalGame
      ? last.hasOpenDistance
            ? last
            : last.copyWith(
                distanceIndex: math.min(
                  (last.distanceIndex ?? -1) + 1,
                  FormatConfig.standardDistanceCount - 1,
                ),
              )
      : StationDef.blank.copyWith(points: last.points);

  /// Whether a personal game's stations are added and removed one by one,
  /// and not decided by the way to play.
  bool get _canChooseStations =>
      widget.personalGame && !_ladderOn && !_byMakes && !_forceOneStation;

  void _removeStation(int index) {
    setState(() {
      _stations = _normalizeKeys([..._stations]..removeAt(index));
    });
    _emit();
  }

  void _applyStationCount(int newCount) {
    if (widget.structureLocked) return;
    final int clamped = math.max(1, math.min(newCount, 36));
    final current = List<StationDef>.from(_stations);
    if (clamped > current.length) {
      for (int i = current.length; i < clamped; i++) {
        current.add(
          current.isEmpty
              ? StationDef.blank
              : widget.personalGame
              ? nextStation(current)
              : _stationAfter(current.last),
        );
      }
    } else if (clamped < current.length) {
      current.removeRange(clamped, current.length);
    }
    setState(() => _stations = _normalizeKeys(current));
    _emit();
  }

  @override
  Widget build(BuildContext context) {
    final locked = widget.structureLocked;
    final standardDistances = _standardDistances(context);

    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!widget.personalGame) ...[
          TextField(
            controller: _nameCtrl,
            enabled: !locked,
            decoration: InputDecoration(
              labelText: 'Format name *',
              hintText: 'Enter a unique name',
              errorText: _nameError,
            ),
            onChanged: (_) => _emit(),
          ),
          const VerticalGap.small(),
          _buildDistanceModeSection(locked),
          const VerticalGap.medium(),
        ],
        _buildRoundEndSection(locked),
        if (!widget.personalGame) _buildSaveToStats(locked),
        const VerticalGap.small(),
        if (_ladderOn)
          const SizedBox.shrink()
        else if (!locked && _byMakes)
          AppText.bodySmall(
            '${_stations.length} stations, one per number of makes',
            fontWeight: FontWeight.bold,
          )
        else if (!locked && _forceOneStation)
          AppText.bodySmall(
            widget.personalGame
                ? 'One station: set the distance it starts at.'
                : 'One station: set the starting distance on S1.',
            fontWeight: FontWeight.bold,
          )
        else if (widget.personalGame)
          AppText.heading2('Stations')
        else if (!locked)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText.bodySmall(
                'Stations (min 1 - max 36)',
                fontWeight: FontWeight.bold,
              ),
              const VerticalGap.tiny(),
              SizedBox(
                width: 180,
                child: Card(
                  child: DropdownButton<int>(
                    borderRadius: BorderRadius.circular(8),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    underline: Container(),
                    value: math.max(1, math.min(_stations.length, 36)),
                    items: List.generate(
                      36,
                      (index) => DropdownMenuItem(
                        value: index + 1,
                        child: AppText.body('${index + 1}'),
                      ),
                    ),
                    onChanged: (value) {
                      if (value != null) {
                        _applyStationCount(value);
                      }
                    },
                  ),
                ),
              ),
            ],
          ),
      ],
    );

    final list = ListView.builder(
      itemCount: _stations.length,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemBuilder: (context, index) => _StationTile(
        key: ValueKey('tile_${index}_${_stations[index].key}'),
        index: index,
        station: _stations[index],
        distanceMode: _distanceMode,
        onePointPerHit:
            _roundEnd == RoundEnd.survival ||
            _roundEnd == RoundEnd.time ||
            _gauntlet,
        // Lose missed putts: one per life. By makes: set for all above.
        puttsFixed: _losePutts || _byMakes,
        noBonuses: _timeLimitOn,
        standardDistances: standardDistances,
        availableTags: widget.availableTags,
        customDistanceUnit: _distanceUnit,
        locked: locked,
        personalGame: widget.personalGame,
        canBeOpen: _canBeOpen,
        onRemove: _canChooseStations && _stations.length > 1
            ? () => _removeStation(index)
            : null,
        onChanged: (upd) {
          setState(() => _stations[index] = upd);
          _emit();
        },
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const VerticalGap.small(),
        header,
        const VerticalGap.small(),
        // A ladder's stations come from its first and last distance.
        if (!_ladderOn) list,
        if (_canChooseStations && _stations.length < 36) ...[
          const VerticalGap.small(),
          AppButton.outlined(
            label: 'Add station',
            icon: Icons.add,
            onPressed: () => _applyStationCount(_stations.length + 1),
          ),
        ],
      ],
    );
  }
}

class _StationTile extends StatefulWidget {
  const _StationTile({
    super.key,
    required this.index,
    required this.station,
    required this.distanceMode,
    this.onePointPerHit = false,
    this.puttsFixed = false,
    this.noBonuses = false,
    required this.standardDistances,
    required this.availableTags,
    required this.customDistanceUnit,
    required this.locked,
    required this.onChanged,
    this.personalGame = false,
    this.canBeOpen = false,
    this.onRemove,
  });

  final int index;
  final StationDef station;
  final StationDistanceMode distanceMode;

  /// See [StationsEditor.personalGame].
  final bool personalGame;

  /// Whether the distance can be random or chosen while playing.
  final bool canBeOpen;

  /// Removes the station, or null when it can't be removed.
  final VoidCallback? onRemove;

  /// HORSE: every hit is one point, so the station's points per hit and
  /// scoring options are hidden.
  final bool onePointPerHit;

  /// Lose missed putts: S1's putts follow the lives, so they're not edited
  /// here.
  final bool puttsFixed;

  /// Time limit: the putts at the buzzer can be fewer than the station's,
  /// so its bonuses don't apply.
  final bool noBonuses;

  /// Standard distance labels in the editing admin's unit setting.
  final List<String> standardDistances;
  final List<String> availableTags;

  /// 'meter' or 'feet'; only used in custom mode.
  final String customDistanceUnit;
  final bool locked;

  String get customDistanceUnitLabel =>
      customDistanceUnit == 'meter' ? 'm' : 'ft';
  final ValueChanged<StationDef> onChanged;

  @override
  State<_StationTile> createState() => _StationTileState();
}

class _StationTileState extends State<_StationTile> {
  late StationDef _currentStation;
  late TextEditingController _labelCtrl;
  late TextEditingController _customDistanceCtrl;
  late TextEditingController _weightCtrl;
  late TextEditingController _descriptionCtrl;
  late TextEditingController _newTagCtrl;
  late final ScrollController _labelScrollCtrl;
  late final ScrollController _descriptionScrollCtrl;
  late final ScrollController _customDistanceScrollCtrl;
  late final ScrollController _weightScrollCtrl;
  late final ScrollController _tagScrollCtrl;
  bool _weightHasError = false;

  @override
  void initState() {
    super.initState();
    _currentStation = widget.station;
    _labelCtrl = TextEditingController(
      text: _currentStation.labelOverride ?? '',
    );
    final distanceState = _distanceFieldStateFor(
      _currentStation,
      widget.standardDistances,
    );
    _customDistanceCtrl = TextEditingController(text: distanceState.baseText);
    _newTagCtrl = TextEditingController();
    _labelScrollCtrl = ScrollController(keepScrollOffset: false);
    _descriptionScrollCtrl = ScrollController(keepScrollOffset: false);
    _customDistanceScrollCtrl = ScrollController(keepScrollOffset: false);
    _weightScrollCtrl = ScrollController(keepScrollOffset: false);
    _tagScrollCtrl = ScrollController(keepScrollOffset: false);
    _weightHasError = _currentStation.weight < 0;
    _weightCtrl = TextEditingController(
      text: _weightHasError ? '' : _currentStation.weight.toString(),
    );
    _descriptionCtrl = TextEditingController(
      text: _currentStation.description ?? '',
    );
  }

  @override
  void didUpdateWidget(covariant _StationTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.station != widget.station ||
        oldWidget.distanceMode != widget.distanceMode ||
        oldWidget.customDistanceUnit != widget.customDistanceUnit ||
        !listEquals(oldWidget.standardDistances, widget.standardDistances)) {
      _currentStation = widget.station;
      _labelCtrl.text = _currentStation.labelOverride ?? '';
      final distanceState = _distanceFieldStateFor(
        _currentStation,
        widget.standardDistances,
      );
      _customDistanceCtrl.text = distanceState.baseText;
      _weightHasError = _currentStation.weight < 0;
      final String nextWeightText = _weightHasError
          ? ''
          : _currentStation.weight.toString();
      if (_weightCtrl.text != nextWeightText) {
        _weightCtrl
          ..text = nextWeightText
          ..selection = TextSelection.collapsed(offset: nextWeightText.length);
      }
      // The description is stored trimmed. Only an outside change replaces
      // the text, so typing keeps its spaces and cursor.
      final String nextDescription = _currentStation.description ?? '';
      if (_descriptionCtrl.text.trim() != nextDescription) {
        _descriptionCtrl.text = nextDescription;
      }
    }
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    _customDistanceCtrl.dispose();
    _newTagCtrl.dispose();
    _labelScrollCtrl.dispose();
    _descriptionScrollCtrl.dispose();
    _customDistanceScrollCtrl.dispose();
    _weightScrollCtrl.dispose();
    _tagScrollCtrl.dispose();
    _weightCtrl.dispose();
    _descriptionCtrl.dispose();
    super.dispose();
  }

  /// Brings an opened station to the top of the screen so its fields are in
  /// view. Waits for the expand animation (ExpansionTile uses the theme
  /// animation duration) so the scroll range already includes the new
  /// content; otherwise stations near the bottom could not reach the top.
  void _scrollToTopOnExpand(bool expanded) {
    if (!expanded) return;
    Future<void>.delayed(kThemeAnimationDuration, () {
      if (!mounted) return;
      Scrollable.ensureVisible(
        context,
        alignment: 0,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  void _emit(StationDef next) {
    _currentStation = next;
    widget.onChanged(next);
    setState(() {});
  }

  List<String> _normalizedTags(Iterable<String> tags) {
    final seen = <String>{};
    final result = <String>[];
    for (final raw in tags) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty) continue;
      final key = trimmed.toLowerCase();
      if (seen.add(key)) {
        result.add(trimmed);
      }
    }
    return result;
  }

  bool _hasTag(String tag) {
    final key = tag.toLowerCase();
    return _currentStation.tags.any((t) => t.toLowerCase() == key);
  }

  void _toggleTag(String tag, bool shouldSelect) {
    final trimmed = tag.trim();
    if (trimmed.isEmpty) return;
    final List<String> current = List<String>.from(_currentStation.tags);
    final key = trimmed.toLowerCase();
    if (shouldSelect) {
      if (!_hasTag(trimmed)) {
        current.add(trimmed);
      }
    } else {
      current.removeWhere((t) => t.toLowerCase() == key);
    }
    _emit(_currentStation.copyWith(tags: _normalizedTags(current)));
  }

  void _addCustomTag() {
    final value = _newTagCtrl.text.trim();
    if (value.isEmpty) return;
    _newTagCtrl.clear();
    _toggleTag(value, true);
  }

  void _handleDistanceChanged() {
    final digits = _stripDigits(_customDistanceCtrl.text.trim());
    if (digits.isEmpty) {
      _emit(
        _currentStation.copyWith(customDistance: null, distanceIndex: null),
      );
      return;
    }
    _emit(
      _currentStation.copyWith(customDistance: digits, distanceIndex: null),
    );
  }

  @override
  Widget build(BuildContext context) {
    final locked = widget.locked;
    final s = _currentStation;

    final labelText = (s.labelOverride ?? '').trim();

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      // Keeps the rounded corners when the station is open.
      clipBehavior: widget.personalGame ? Clip.antiAlias : null,
      child: ExpansionTile(
        key: PageStorageKey('station_${s.key}_${widget.index}'),
        onExpansionChanged: _scrollToTopOnExpand,
        tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        childrenPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 8,
        ),
        leading: CircleAvatar(
          backgroundColor: context.appColors.secondary.withValues(alpha: 0.15),
          foregroundColor: context.appColors.secondary,
          child: Text(
            '${widget.index + 1}',
            style: context.appText.body
                .copyWith(fontWeight: FontWeight.bold)
                .copyWith(color: context.appColors.secondary),
          ),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppText.body(
              labelText.isNotEmpty ? labelText : 'Station ${widget.index + 1}',
              overflow: TextOverflow.ellipsis,
              fontWeight: FontWeight.bold,
            ),
            AppText.bodySmall(_summaryLine(s)),
          ],
        ),
        children: [
          if (!widget.personalGame) ...[
            _buildLabelEditor(locked, s),
            const VerticalGap.small(),
            if (!locked || s.description != null) ...[
              _buildDescriptionEditor(locked, s),
              const VerticalGap.small(),
            ],
          ],
          _buildPuttsPickerRow(locked || widget.puttsFixed, s),
          const VerticalGap.small(),
          if (widget.distanceMode != StationDistanceMode.none) ...[
            _buildDistanceSection(locked, s),
            const VerticalGap.small(),
          ],
          if (!widget.onePointPerHit) ...[
            _buildWeightSection(locked, s),
            const VerticalGap.small(),
            _StationScoringSection(
              points: s.points,
              noBonuses: widget.noBonuses,
              locked: locked,
              onChanged: (p) => _emit(_currentStation.copyWith(points: p)),
            ),
            const VerticalGap.small(),
          ],
          if (!widget.personalGame) _buildTagsSection(locked),
          if (widget.onRemove != null)
            AppButton.text(
              label: 'Remove station',
              icon: Icons.delete_outline,
              onPressed: widget.onRemove,
            ),
        ],
      ),
    );
  }

  Widget _buildTagsSection(bool locked) {
    final List<String> sourceTags = locked
        ? List<String>.from(_currentStation.tags)
        : {
            ...widget.availableTags.map((e) => e.trim()),
            ..._currentStation.tags,
          }.where((element) => element.isNotEmpty).toList();
    sourceTags.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

    final chips = sourceTags.isEmpty && _currentStation.tags.isEmpty
        ? <Widget>[]
        : sourceTags.map((tag) {
            final bool selected = _hasTag(tag);
            if (locked) {
              return Chip(
                label: Text(tag),
                backgroundColor: selected ? context.appColors.success : null,
              );
            }
            return FilterChip(
              label: Text(
                tag,
                style: selected
                    ? context.appText.bodySmall.copyWith(
                        fontWeight: FontWeight.bold,
                        color: context.appColors.onSuccess,
                      )
                    : context.appText.bodySmall.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
              ),
              selected: selected,
              selectedColor: context.appColors.success,
              checkmarkColor: context.appColors.onSuccess,
              onSelected: (value) => _toggleTag(tag, value),
            );
          }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppText.bodySmall('Tags', fontWeight: FontWeight.bold),
        const VerticalGap.tiny(),
        if (chips.isEmpty)
          AppText.bodySmall(locked ? 'No tags' : 'Select tags or add your own')
        else
          Wrap(spacing: 6, runSpacing: -4, children: chips),
        if (!locked) ...[
          const VerticalGap.small(),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _newTagCtrl,
                  scrollController: _tagScrollCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Add custom tag',
                  ),
                  onSubmitted: (_) => _addCustomTag(),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.add_circle_outline),
                tooltip: 'Add tag',
                onPressed: _addCustomTag,
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildLabelEditor(bool locked, StationDef station) {
    final labelText = (station.labelOverride ?? '').trim();
    if (locked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppText.bodySmall('Station label', fontWeight: FontWeight.bold),
          const VerticalGap.tiny(),
          AppText.bodySmall(labelText.isNotEmpty ? labelText : 'Locked'),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppText.bodySmall('Station label', fontWeight: FontWeight.bold),
        const VerticalGap.tiny(),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _labelCtrl,
                scrollController: _labelScrollCtrl,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  hintText: 'Enter station label',
                ),
                onChanged: (txt) {
                  final nextValue = txt.trim().isEmpty ? null : txt;
                  _emit(station.copyWith(labelOverride: nextValue));
                },
                onSubmitted: (_) => FocusScope.of(context).unfocus(),
              ),
            ),
            IconButton(
              tooltip: 'Done editing label',
              icon: const Icon(Icons.check_circle_outline),
              onPressed: () => FocusScope.of(context).unfocus(),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDescriptionEditor(bool locked, StationDef station) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppText.bodySmall('Description', fontWeight: FontWeight.bold),
        const VerticalGap.tiny(),
        if (locked)
          AppText.bodySmall(station.description ?? '')
        else
          TextField(
            key: ValueKey('station_description_${widget.index}'),
            controller: _descriptionCtrl,
            scrollController: _descriptionScrollCtrl,
            minLines: 2,
            maxLines: 5,
            maxLength: StationDef.maxDescriptionLength,
            // Long text wraps, and the keyboard keeps its Done button.
            keyboardType: TextInputType.text,
            textInputAction: TextInputAction.done,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: 'Tell players about this station (optional)',
            ),
            onChanged: (txt) => _emit(_currentStation.withDescription(txt)),
            onSubmitted: (_) => FocusScope.of(context).unfocus(),
          ),
      ],
    );
  }

  Widget _buildPuttsPickerRow(bool locked, StationDef station) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppText.bodySmall('Putts per station', fontWeight: FontWeight.bold),
        const VerticalGap.tiny(),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            AppText.body('${station.putts} putts'),
            Row(
              children: [
                IconButton(
                  tooltip: 'Decrease putts',
                  icon: const Icon(Icons.remove_circle_outline),
                  onPressed: locked || station.putts <= 1
                      ? null
                      : () {
                          final int next = math.max(station.putts - 1, 1);
                          _emit(station.copyWith(putts: next));
                        },
                ),
                IconButton(
                  tooltip: 'Increase putts',
                  icon: const Icon(Icons.add_circle_outline),
                  onPressed: locked || station.putts >= StationDef.maxPutts
                      ? null
                      : () {
                          final int next = math.min(
                            station.putts + 1,
                            StationDef.maxPutts,
                          );
                          _emit(station.copyWith(putts: next));
                        },
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  /// "10 m · 3 putts", or just "3 putts" when the station has no distance.
  String _summaryLine(StationDef s) {
    final String? distance = s.choosesDistance
        ? _chooseLabel
        : s.isRandom
        ? _randomText(s)
        : FormatConfig(
            id: '',
            name: '',
            version: 1,
            stations: const <StationDef>[],
            distanceUnit: widget.customDistanceUnit,
            distanceMode: widget.distanceMode,
          ).stationDistanceText(s, widget.standardDistances);
    final String putts = '${s.putts} ${s.putts == 1 ? 'putt' : 'putts'}';
    return distance == null ? putts : '$distance · $putts';
  }

  /// 'Random 5m to 8m'.
  String _randomText(StationDef s) {
    String label(int i) =>
        widget.standardDistances[math.min(
          i,
          widget.standardDistances.length - 1,
        )];
    return 'Random ${label(s.distanceIndex!)} to '
        '${label(s.maxDistanceIndex!)}';
  }

  Widget _buildDistanceSection(bool locked, StationDef s) {
    if (widget.distanceMode == StationDistanceMode.standard) {
      return _buildStandardDistancePicker(locked, s);
    }
    return _buildCustomDistanceField(locked);
  }

  /// Choice in the distance list that draws it at random.
  static const int _randomChoice = -2;

  /// Choice in the distance list that asks the player at the station.
  static const int _chooseChoice = -3;
  static const String _chooseLabel = 'Select per station';

  /// How many distances further out a new random range goes.
  static const int _randomSpan = 3;

  void _pickDistance(int choice) {
    if (choice == _chooseChoice) {
      _emit(
        _currentStation.copyWith(
          distanceIndex: math.max(0, _currentStation.distanceIndex ?? 0),
          maxDistanceIndex: null,
          choosesDistance: true,
          customDistance: null,
        ),
      );
      return;
    }
    if (choice != _randomChoice) {
      _emit(
        _currentStation.copyWith(
          distanceIndex: choice,
          maxDistanceIndex: null,
          choosesDistance: false,
          customDistance: null,
        ),
      );
      return;
    }
    if (_currentStation.isRandom) return;
    // Starts around the distance the station had.
    final int last = widget.standardDistances.length - 1;
    final int from = math.max(0, _currentStation.distanceIndex ?? 0);
    final int max = math.min(from + _randomSpan, last);
    _setRange(math.min(from, math.max(0, max - _randomSpan)), max);
  }

  void _setRange(int min, int max) => _emit(
    _currentStation.copyWith(
      distanceIndex: min,
      maxDistanceIndex: max,
      choosesDistance: false,
      customDistance: null,
    ),
  );

  /// Shortest and longest distance to draw from. Picking one past the other
  /// moves both, so the range is always valid.
  Widget _buildRandomRange(bool locked, StationDef s) {
    final int min = s.distanceIndex!;
    final int max = s.maxDistanceIndex!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const VerticalGap.small(),
        Row(
          children: [
            Expanded(
              child: _rangePicker(
                'Min distance',
                min,
                locked ? null : (v) => _setRange(v, math.max(v, max)),
              ),
            ),
            const HorizontalGap.small(),
            Expanded(
              child: _rangePicker(
                'Max distance',
                max,
                locked ? null : (v) => _setRange(math.min(min, v), v),
              ),
            ),
          ],
        ),
        const VerticalGap.tiny(),
        AppText.bodySmall(
          'A new distance is picked every time you putt here.',
          color: context.appColors.textMuted,
        ),
      ],
    );
  }

  Widget _rangePicker(String title, int value, ValueChanged<int>? onPick) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppText.bodySmall(title, fontWeight: FontWeight.bold),
          const VerticalGap.tiny(),
          DropdownButtonFormField<int>(
            key: ValueKey('${title}_${widget.index}_$value'),
            initialValue: value,
            isExpanded: true,
            decoration: const InputDecoration(border: OutlineInputBorder()),
            items: [
              for (final (i, label) in widget.standardDistances.indexed)
                DropdownMenuItem(value: i, child: AppText.body(label)),
            ],
            onChanged: onPick == null
                ? null
                : (v) {
                    if (v != null) onPick(v);
                  },
          ),
        ],
      );

  Widget _buildStandardDistancePicker(bool locked, StationDef s) {
    final List<String> labels = widget.standardDistances;
    final int di = s.distanceIndex ?? -1;
    final int value = s.choosesDistance
        ? _chooseChoice
        : s.isRandom
        ? _randomChoice
        : (di >= 0 && di < labels.length)
        ? di
        : -1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppText.bodySmall('Distance', fontWeight: FontWeight.bold),
        const VerticalGap.tiny(),
        DropdownButtonFormField<int>(
          // Keyed on the value so an outside change (mode switch clearing
          // distances) resets the field, which otherwise keeps its own state.
          key: ValueKey('std_dst_${widget.index}_$value'),
          initialValue: value,
          isExpanded: true,
          decoration: const InputDecoration(border: OutlineInputBorder()),
          items: [
            if (!widget.personalGame || value == -1)
              DropdownMenuItem(value: -1, child: AppText.body('Not set')),
            for (int i = 0; i < labels.length; i++)
              DropdownMenuItem(value: i, child: AppText.body(labels[i])),
            if (widget.canBeOpen || s.choosesDistance)
              DropdownMenuItem(
                value: _chooseChoice,
                child: AppText.body(_chooseLabel),
              ),
            if (widget.canBeOpen || s.isRandom)
              DropdownMenuItem(
                value: _randomChoice,
                child: AppText.body('Random'),
              ),
          ],
          onChanged: locked ? null : (v) => _pickDistance(v ?? -1),
        ),
        if (s.isRandom) _buildRandomRange(locked, s),
        if (s.choosesDistance) ...[
          const VerticalGap.tiny(),
          AppText.bodySmall(
            'You choose the distance every time, right before you putt here.',
            color: context.appColors.textMuted,
          ),
        ],
      ],
    );
  }

  Widget _buildCustomDistanceField(bool locked) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppText.bodySmall('Distance', fontWeight: FontWeight.bold),
        const VerticalGap.tiny(),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _customDistanceCtrl,
                scrollController: _customDistanceScrollCtrl,
                enabled: !locked,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(3),
                ],
                decoration: InputDecoration(
                  border: const OutlineInputBorder(),
                  suffixText: widget.customDistanceUnitLabel,
                ),
                onChanged: (_) => _handleDistanceChanged(),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildWeightSection(bool locked, StationDef station) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppText.bodySmall('Points per hit', fontWeight: FontWeight.bold),
        const VerticalGap.tiny(),
        TextField(
          controller: _weightCtrl,
          scrollController: _weightScrollCtrl,
          enabled: !locked,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(2),
          ],
          decoration: InputDecoration(
            border: const OutlineInputBorder(),
            errorText: _weightHasError ? 'Field required' : null,
          ),
          onChanged: (txt) {
            if (txt.isEmpty) {
              if (!_weightHasError) {
                setState(() => _weightHasError = true);
              }
              // -1 marks "not filled in". It fails validation, so the
              // format can't be applied or saved until a value is entered.
              // Emitting 0 here used to silently save 0 points.
              if (station.weight != -1) {
                _emit(station.copyWith(weight: -1));
              }
              return;
            }
            final parsed = int.tryParse(txt);
            if (parsed == null) {
              if (!_weightHasError) {
                setState(() => _weightHasError = true);
              }
              return;
            }
            final int next = parsed < 0 ? 0 : parsed;
            if (_weightHasError) {
              setState(() => _weightHasError = false);
            }
            if (next != parsed) {
              final textValue = next.toString();
              _weightCtrl
                ..text = textValue
                ..selection = TextSelection.collapsed(offset: textValue.length);
            }
            if (next != station.weight) {
              _emit(station.copyWith(weight: next));
            }
          },
        ),
      ],
    );
  }
}

class _DistanceFieldState {
  final String baseText;
  const _DistanceFieldState({required this.baseText});
}

_DistanceFieldState _distanceFieldStateFor(
  StationDef station,
  List<String> standardDistances,
) {
  String baseText = '';

  final custom = station.customDistance?.trim();
  if (custom != null && custom.isNotEmpty) {
    final StringBuffer sanitizedBuffer = StringBuffer();
    for (final int code in custom.codeUnits) {
      final bool isDigit = code >= 48 && code <= 57;
      final bool isDot = code == 46;
      if (isDigit || isDot) {
        sanitizedBuffer.writeCharCode(code);
      }
    }
    final sanitized = sanitizedBuffer.toString();
    final parsed = double.tryParse(sanitized);
    if (parsed != null) {
      baseText = parsed.truncate().toString();
    } else {
      baseText = _stripDigits(custom);
    }
    return _DistanceFieldState(baseText: baseText);
  }

  final di = station.distanceIndex;
  if (di != null && di >= 0 && di < standardDistances.length) {
    final raw = standardDistances[di];
    baseText = _stripDigits(raw);
    return _DistanceFieldState(baseText: baseText);
  }

  return _DistanceFieldState(baseText: baseText);
}

String _stripDigits(String value) {
  final StringBuffer digits = StringBuffer();
  for (final int code in value.codeUnits) {
    if (code >= 48 && code <= 57) {
      digits.writeCharCode(code);
    }
  }
  return digits.toString();
}

/// Convenience wrappers so legacy callers that import only `stations_editor.dart`
/// can open the viewer/editor bottom sheets without importing another file.
Future<void> showStationsViewerFromEditor(
  BuildContext context, {
  required String title,
  required String templateName,
  required FormatConfig templateConfig,
  required List<String> availableTags,
}) async {
  return showStationsViewerSheet(
    context,
    title: title,
    templateName: templateName,
    templateConfig: templateConfig,
    availableTags: availableTags,
  );
}

Future<void> showStationsEditorFromEditor(
  BuildContext context, {
  required String title,
  required FormatConfig initial,
  required List<String> availableTags,
  required Set<String> existingNamesLower,
  required Future<void> Function(FormatConfig cfg) onApply,
  Future<void> Function(FormatConfig cfg)? onSaveFormat,
  Future<void> Function(FormatConfig cfg)? onSaveAsNew,
  Future<void> Function(FormatConfig cfg)? onChangedLive,
  Future<void> Function()? onDelete,
  StationsExtraValidate? validate,
  bool showApplyButton = true,
}) async {
  return showStationsEditorSheet(
    context,
    title: title,
    initial: initial,
    availableTags: availableTags,
    existingNamesLower: existingNamesLower,
    onApply: onApply,
    onSaveFormat: onSaveFormat,
    onSaveAsNew: onSaveAsNew,
    onChangedLive: onChangedLive,
    onDelete: onDelete,
    validate: validate,
    showApplyButton: showApplyButton,
  );
}

/// On/off switch and a points choice for one bonus.
class _BonusRow extends StatelessWidget {
  const _BonusRow({
    required this.label,
    required this.enabled,
    required this.value,
    required this.choices,
    required this.locked,
    required this.onEnabled,
    required this.onValue,
  });

  final String label;
  final bool enabled;
  final int value;
  final List<int> choices;
  final bool locked;
  final ValueChanged<bool> onEnabled;
  final ValueChanged<int> onValue;

  static String pointsLabel(int extra) =>
      '+$extra ${extra == 1 ? 'pt' : 'pts'}';

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Switch.adaptive(
          value: enabled,
          activeTrackColor: context.appColors.secondary,
          onChanged: locked ? null : onEnabled,
        ),
        const HorizontalGap.small(),
        Expanded(child: AppText.body(label)),
        DropdownButton<int>(
          value: choices.contains(value) ? value : choices.first,
          underline: const SizedBox.shrink(),
          items: [
            for (final int c in choices)
              DropdownMenuItem(value: c, child: AppText.body(pointsLabel(c))),
          ],
          onChanged: locked || !enabled
              ? null
              : (v) {
                  if (v != null) onValue(v);
                },
        ),
      ],
    );
  }
}

/// Fixed/escalating choice and the three bonuses for one station.
class _StationScoringSection extends StatelessWidget {
  const _StationScoringSection({
    required this.points,
    this.noBonuses = false,
    required this.locked,
    required this.onChanged,
  });

  final StationPointsRules points;
  final bool locked;

  /// Time limit: bonuses don't apply, so they're not offered.
  final bool noBonuses;

  Widget _bonusRow(
    String label,
    StationBonus bonus,
    List<int> choices,
    ValueChanged<StationBonus> update,
  ) => _BonusRow(
    label: label,
    enabled: bonus.enabled,
    value: bonus.points,
    choices: choices,
    locked: locked,
    onEnabled: (v) => update(bonus.copyWith(enabled: v)),
    onValue: (pts) => update(bonus.copyWith(points: pts)),
  );

  final ValueChanged<StationPointsRules> onChanged;

  /// Escalating stations can't have bonuses, so switching to it turns them
  /// off (their points are kept for switching back).
  void _setScoring(StationScoring next) {
    if (next == StationScoring.fixed) {
      onChanged(points.copyWith(scoring: next));
      return;
    }
    onChanged(
      points.copyWith(
        scoring: next,
        firstBonus: points.firstBonus.copyWith(enabled: false),
        lastBonus: points.lastBonus.copyWith(enabled: false),
        allBonus: points.allBonus.copyWith(enabled: false),
      ),
    );
  }

  String _scoringHelp() => switch (points.scoring) {
    StationScoring.fixed => 'Each make is worth the points per hit.',
    StationScoring.escalating =>
      'The Nth make is worth N x the points per hit: '
          '1, 3, 6, 10 points with 1 point per hit.',
  };

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppText.bodySmall('Scoring', fontWeight: FontWeight.bold),
        const VerticalGap.tiny(),
        ThemedToggle<StationScoring>(
          values: StationScoring.values,
          selected: points.scoring,
          labelFor: (m) => m.label,
          onChanged: locked ? null : _setScoring,
        ),
        const VerticalGap.tiny(),
        AppText.bodySmall(_scoringHelp(), color: context.appColors.textMuted),
        const VerticalGap.small(),
        AppText.bodySmall('Bonuses', fontWeight: FontWeight.bold),
        if (noBonuses)
          AppText.bodySmall(
            "Bonuses don't apply with a time limit.",
            color: context.appColors.textMuted,
          )
        else if (!points.bonusesAllowed)
          AppText.bodySmall(
            'Bonuses are only available with fixed scoring.',
            color: context.appColors.textMuted,
          )
        else ...[
          _bonusRow(
            'Made the first putt',
            points.firstBonus,
            StationPointsRules.puttBonusChoices,
            (b) => onChanged(points.copyWith(firstBonus: b)),
          ),
          _bonusRow(
            'Made the last putt',
            points.lastBonus,
            StationPointsRules.puttBonusChoices,
            (b) => onChanged(points.copyWith(lastBonus: b)),
          ),
          _bonusRow(
            'Made every putt',
            points.allBonus,
            StationPointsRules.allBonusChoices,
            (b) => onChanged(points.copyWith(allBonus: b)),
          ),
          AppText.bodySmall(
            "Bonus points are added on top of the station's points.",
            color: context.appColors.textMuted,
          ),
        ],
        if (!noBonuses && points.needsPuttOrder) ...[
          const VerticalGap.tiny(),
          AppText.bodySmall(
            'With a first or last putt bonus, scorers mark Made first or Made '
            'last on the score buttons before tapping the hits.',
            color: context.appColors.textMuted,
          ),
        ],
      ],
    );
  }
}
