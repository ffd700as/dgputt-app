import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/own_game_way.dart';
import 'package:dgputt/screens/custom_game/widgets/setup_fields.dart';
import 'package:dgputt/screens/custom_game/widgets/station_fields.dart';
import 'package:dgputt/screens/custom_game/widgets/station_setup_list.dart';
import 'package:dgputt/utils/next_station.dart';
import 'package:dgputt/utils/own_game_setup.dart';
import 'package:dgputt/utils/own_game_summary.dart';
import 'package:material_ui/material_ui.dart';

/// The stations of a game and how many times they are played through.
class StationsSection extends StatefulWidget {
  const StationsSection({
    super.key,
    required this.config,
    required this.onChanged,
    required this.distances,
  });

  final FormatConfig config;
  final ValueChanged<FormatConfig> onChanged;

  /// Standard distance labels in the player's own unit.
  final List<String> distances;

  static const int maxStations = 36;

  @override
  State<StationsSection> createState() => _StationsSectionState();
}

class _StationsSectionState extends State<StationsSection> {
  /// The station whose fields show.
  int? _open;

  FormatConfig get _config => widget.config;
  List<StationDef> get _stations => _config.stations;

  @override
  void didUpdateWidget(StationsSection old) {
    super.didUpdateWidget(old);
    if (old.config.stationPlan != _config.stationPlan) _open = null;
  }

  void _setStations(List<StationDef> stations) =>
      widget.onChanged(_config.copyWith(stations: stations));

  void _rearrange(void Function(List<StationDef> stations) change) {
    setState(() => _open = null);
    final stations = [..._stations];
    change(stations);
    _setStations(stations);
  }

  @override
  Widget build(BuildContext context) {
    final plan = _config.stationPlan;
    final note = switch (plan) {
      StationPlan.single when _config.survivalIncreasing =>
        'Where you start. It gets one step longer every time.',
      StationPlan.single => 'One station, with one putt per life.',
      StationPlan.perMake =>
        'One station for each number of makes. You start on the last one.',
      StationPlan.free || StationPlan.ladder => null,
    };
    final laps = _laps();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (note != null) ...[
          AppText.bodySmall(note, color: context.appColors.textMuted),
          const VerticalGap.small(),
        ],
        if (_config.way == OwnGameWay.gauntlet)
          SetupCard(
            children: [
              SetupChoice(
                label: 'Set up',
                values: const [false, true],
                selected: _config.gauntletLadder,
                textOf: (ladder) => ladder ? 'Ladder' : 'Each station',
                onChanged: (v) =>
                    widget.onChanged(_config.copyWith(gauntletLadder: v)),
              ),
              if (plan == StationPlan.ladder) ..._ladder(),
            ],
          ),
        if (_config.way == OwnGameWay.gauntlet && plan != StationPlan.ladder)
          const VerticalGap.small(),
        if (plan != StationPlan.ladder)
          StationSetupList(
            count: _stations.length,
            rowOf: _row,
            onMove: (from, to) =>
                _rearrange((s) => s.insert(to, s.removeAt(from))),
            onAdd:
                plan == StationPlan.free &&
                    _stations.length < StationsSection.maxStations
                ? () => _rearrange((s) => s.add(nextStation(s)))
                : null,
          ),
        if (laps != null) ...[
          const VerticalGap.small(),
          SetupCard(children: [laps]),
        ],
      ],
    );
  }

  Widget _row(int index) {
    final station = _stations[index];
    final free = _config.stationPlan == StationPlan.free;
    final canRearrange = free && _stations.length > 1;
    final hasPoints = _config.way.usesPoints;
    final hasBonuses = _config.way != OwnGameWay.clock;
    final details = stationDetails(
      station,
      hasPoints: hasPoints,
      hasBonuses: hasBonuses,
    );
    return StationSetupRow(
      key: ValueKey('station_$index'),
      index: index,
      distance: stationDistanceLabel(station, widget.distances),
      details: _config.way == OwnGameWay.makes
          ? '$details, after ${countOf(index, 'make')}'
          : details,
      open: index == _open,
      onTap: () => setState(() => _open = index == _open ? null : index),
      canMove: canRearrange,
      onRemove: canRearrange
          ? () => _rearrange((s) => s.removeAt(index))
          : null,
      fields: StationFields(
        station: station,
        distances: widget.distances,
        startsHere: _config.isIncreasingSurvival,
        puttsFixed:
            _config.way == OwnGameWay.makes ||
            (_config.isLosePutts && _config.lives > 1),
        hasPoints: hasPoints,
        hasBonuses: hasBonuses,
        onChanged: (changed) => _setStations([
          for (final (i, s) in _stations.indexed) i == index ? changed : s,
        ]),
      ),
    );
  }

  List<Widget> _ladder() {
    final first = _stations.first.distanceIndex ?? 0;
    final last = _stations.last.distanceIndex ?? 0;
    final putts = _stations.first.putts;
    void change({int? from, int? to, int? each}) => _setStations(
      OwnGameSetup.ladderFrom(from ?? first, to ?? last, each ?? putts),
    );
    Widget distance(String label, int value, ValueChanged<int> onPick) =>
        SetupStepper(
          label: label,
          values: [for (int i = 0; i < widget.distances.length; i++) i],
          value: value,
          textOf: (i) => widget.distances[i],
          onChanged: onPick,
        );
    return [
      distance('Min distance', first, (v) => change(from: v)),
      distance('Max distance', last, (v) => change(to: v)),
      SetupStepper(
        label: 'Putts per attempt',
        values: [for (int n = 1; n <= StationDef.maxPutts; n++) n],
        value: putts,
        help:
            '${countOf(_stations.length, 'station')}, one for every distance '
            'from ${widget.distances[first]} to ${widget.distances[last]}.',
        onChanged: (v) => change(each: v),
      ),
    ];
  }

  Widget? _laps() => switch (_config.way) {
    OwnGameWay.score || OwnGameWay.time => SetupNumber(
      label: 'Laps',
      value: _config.rounds,
      min: 1,
      max: FormatConfig.maxRounds,
      help: _config.rounds > 1
          ? 'You play through all the stations ${_config.rounds} times.'
          : 'One lap is every station once.',
      onChanged: (v) => widget.onChanged(_config.copyWith(rounds: v)),
    ),
    OwnGameWay.target => _maxLaps(
      until: 'reach the points',
      also: 'short of the points',
    ),
    OwnGameWay.survival => _maxLaps(
      until: 'run out of lives',
      also: 'with lives left',
    ),
    OwnGameWay.clock || OwnGameWay.gauntlet || OwnGameWay.makes => null,
  };

  Widget _maxLaps({required String until, required String also}) =>
      SetupStepper(
        label: 'Max laps',
        values: FormatConfig.maxLapChoices,
        value: _config.maxLaps,
        textOf: (v) => v == FormatConfig.unlimitedLaps ? 'No limit' : '$v',
        help: _config.hasLapLimit
            ? 'The game ends after ${countOf(_config.maxLaps, 'lap')}, also '
                  '$also.'
            : 'The stations repeat until you $until.',
        onChanged: (v) => widget.onChanged(_config.copyWith(maxLaps: v)),
      );
}

/// '20 putts', or '20 putts per lap' where the stations are played through
/// more than once.
String stationsTotal(FormatConfig config) {
  final putts = countOf(config.totalPutts, 'putt');
  return switch (config.way) {
    OwnGameWay.gauntlet ||
    OwnGameWay.makes => countOf(config.stations.length, 'station'),
    OwnGameWay.score ||
    OwnGameWay.time => config.playedRounds > 1 ? '$putts per lap' : putts,
    OwnGameWay.clock ||
    OwnGameWay.target ||
    OwnGameWay.survival => '$putts per lap',
  };
}
