import 'dart:math' as math;

import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/screens/custom_game/widgets/setup_fields.dart';
import 'package:dgputt/utils/own_game_summary.dart';
import 'package:material_ui/material_ui.dart';

/// How the distance of a station is decided.
enum _DistanceKind {
  set('Set'),
  random('Random'),
  chosen('Select per station');

  const _DistanceKind(this.label);

  final String label;

  static _DistanceKind of(StationDef s) => s.choosesDistance
      ? chosen
      : s.isRandom
      ? random
      : set;
}

/// What can be changed at one station: distance and putts, and the points
/// behind a line that says what they are.
class StationFields extends StatelessWidget {
  const StationFields({
    super.key,
    required this.station,
    required this.onChanged,
    required this.distances,
    this.startsHere = false,
    this.puttsFixed = false,
    this.hasPoints = true,
    this.hasBonuses = true,
  });

  final StationDef station;
  final ValueChanged<StationDef> onChanged;

  /// Standard distance labels in the player's own unit.
  final List<String> distances;

  /// The distance goes up from here, so it has to be a set one.
  final bool startsHere;

  /// The putts are decided by how the game is played.
  final bool puttsFixed;
  final bool hasPoints;

  /// Not with a time limit: the putts at the end can be fewer than the
  /// station's.
  final bool hasBonuses;

  /// How many distances further out a new random range goes.
  static const int _randomSpan = 3;

  /// '2 per hit, 1 bonus'.
  static String pointsText(StationDef s, {required bool hasBonuses}) {
    final rules = s.points;
    final growing = rules.scoring == StationScoring.escalating;
    final bonuses = !hasBonuses || growing
        ? 0
        : [
            rules.firstBonus,
            rules.lastBonus,
            rules.allBonus,
          ].where((b) => b.enabled).length;
    return [
      '${s.weight < 0 ? '?' : s.weight} per hit',
      if (growing) 'growing',
      if (bonuses > 0) bonuses == 1 ? '1 bonus' : '$bonuses bonuses',
    ].join(', ');
  }

  void _setKind(_DistanceKind kind) {
    final at = math.max(0, station.distanceIndex ?? 0);
    final last = distances.length - 1;
    onChanged(switch (kind) {
      _DistanceKind.set => station.copyWith(
        distanceIndex: at,
        maxDistanceIndex: null,
        choosesDistance: false,
      ),
      // Starts at the distance the station had.
      _DistanceKind.random => station.copyWith(
        distanceIndex: math.min(at, last - _randomSpan),
        maxDistanceIndex: math.min(at + _randomSpan, last),
        choosesDistance: false,
      ),
      _DistanceKind.chosen => station.copyWith(
        distanceIndex: at,
        maxDistanceIndex: null,
        choosesDistance: true,
      ),
    });
  }

  Widget _distance(String label, int value, ValueChanged<int> onPick) =>
      SetupStepper(
        label: label,
        values: [for (int i = 0; i < distances.length; i++) i],
        value: value,
        textOf: (i) => distances[i],
        onChanged: onPick,
      );

  @override
  Widget build(BuildContext context) {
    final s = station;
    final kind = _DistanceKind.of(s);
    final min = math.max(0, s.distanceIndex ?? 0);
    final max = s.maxDistanceIndex ?? min;
    return SetupLines(
      children: [
        if (!startsHere)
          SetupChoice(
            label: 'Distance',
            values: _DistanceKind.values,
            selected: kind,
            textOf: (k) => k.label,
            help: switch (kind) {
              _DistanceKind.set => null,
              _DistanceKind.random =>
                'A new distance is picked every time you putt here.',
              _DistanceKind.chosen =>
                'You choose the distance every time, right before you putt '
                    'here.',
            },
            onChanged: _setKind,
          ),
        if (kind == _DistanceKind.set)
          _distance(
            startsHere ? 'Starts at' : 'Set distance',
            min,
            (v) => onChanged(s.copyWith(distanceIndex: v)),
          ),
        // One past the other takes it along, so the range is always valid.
        if (kind == _DistanceKind.random) ...[
          _distance(
            'Min distance',
            min,
            (v) => onChanged(
              s.copyWith(distanceIndex: v, maxDistanceIndex: math.max(v, max)),
            ),
          ),
          _distance(
            'Max distance',
            max,
            (v) => onChanged(
              s.copyWith(distanceIndex: math.min(min, v), maxDistanceIndex: v),
            ),
          ),
        ],
        if (!puttsFixed)
          SetupStepper(
            label: 'Putts',
            values: [for (int n = 1; n <= StationDef.maxPutts; n++) n],
            value: s.putts,
            onChanged: (v) => onChanged(s.copyWith(putts: v)),
          ),
        if (hasPoints)
          ColoredBox(
            color: context.appColors.textMuted.withValues(alpha: 0.06),
            child: SetupExpander(
              title: 'Points',
              summary: pointsText(s, hasBonuses: hasBonuses),
              children: _points(s),
            ),
          ),
      ],
    );
  }

  List<Widget> _points(StationDef s) {
    final rules = s.points;
    void change(StationPointsRules points) =>
        onChanged(s.copyWith(points: points));
    return [
      SetupNumber(
        label: 'Points per hit',
        value: s.weight,
        min: 0,
        max: 99,
        onChanged: (v) => onChanged(s.copyWith(weight: v)),
      ),
      SetupChoice(
        label: 'Each make is worth',
        values: StationScoring.values,
        selected: rules.scoring,
        textOf: (v) => v == StationScoring.fixed ? 'The same' : 'More and more',
        help: rules.scoring == StationScoring.fixed
            ? null
            : '1, 2, 3 and 4 makes give ${[
                    for (final n in const [1, 3, 6, 10]) n * math.max(0, s.weight),
                  ].join(', ')} '
                  'points.${hasBonuses ? ' No bonuses.' : ''}',
        onChanged: (v) => change(_scoredAs(rules, v)),
      ),
      if (hasBonuses && rules.bonusesAllowed) ...[
        _bonus(
          'Bonus, first putt made',
          rules.firstBonus,
          StationPointsRules.puttBonusChoices,
          (b) => change(rules.copyWith(firstBonus: b)),
        ),
        _bonus(
          'Bonus, last putt made',
          rules.lastBonus,
          StationPointsRules.puttBonusChoices,
          (b) => change(rules.copyWith(lastBonus: b)),
        ),
        _bonus(
          'Bonus, every putt made',
          rules.allBonus,
          StationPointsRules.allBonusChoices,
          (b) => change(rules.copyWith(allBonus: b)),
        ),
      ],
    ];
  }

  /// Growing points can't have bonuses, so choosing them turns those off.
  static StationPointsRules _scoredAs(
    StationPointsRules rules,
    StationScoring scoring,
  ) => scoring == StationScoring.fixed
      ? rules.copyWith(scoring: scoring)
      : rules.copyWith(
          scoring: scoring,
          firstBonus: rules.firstBonus.copyWith(enabled: false),
          lastBonus: rules.lastBonus.copyWith(enabled: false),
          allBonus: rules.allBonus.copyWith(enabled: false),
        );

  Widget _bonus(
    String label,
    StationBonus bonus,
    List<int> choices,
    ValueChanged<StationBonus> onPick,
  ) => SetupStepper(
    label: label,
    values: [0, ...choices],
    value: bonus.extra,
    textOf: (v) => v == 0 ? 'Off' : '+$v',
    onChanged: (v) => onPick(
      v == 0
          ? bonus.copyWith(enabled: false)
          : StationBonus(enabled: true, points: v),
    ),
  );
}

/// '5m', 'Random 5m to 8m' or 'Select per station'.
String stationDistanceLabel(StationDef s, List<String> distances) {
  String label(int? i) => distances[(i ?? 0).clamp(0, distances.length - 1)];
  return switch (_DistanceKind.of(s)) {
    _DistanceKind.set => label(s.distanceIndex),
    _DistanceKind.random =>
      'Random ${label(s.distanceIndex)} to ${label(s.maxDistanceIndex)}',
    _DistanceKind.chosen => _DistanceKind.chosen.label,
  };
}

/// '5 putts', and what is special about the points.
String stationDetails(
  StationDef s, {
  required bool hasPoints,
  required bool hasBonuses,
}) {
  final rules = s.points;
  final plain =
      s.weight == 1 &&
      (hasBonuses ? rules.isPlain : rules.scoring == StationScoring.fixed);
  return [
    countOf(s.putts, 'putt'),
    if (hasPoints && !plain)
      StationFields.pointsText(s, hasBonuses: hasBonuses),
  ].join(', ');
}
