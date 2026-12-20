import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/services/league/event_about_service.dart';

/// The ground between the player and the basket.
enum StationGround { flat, uphill, downhill }

enum WinConditionSymbol { stopwatch, hourglass, bullseye, heart, steps, word }

/// How the round is won, as a symbol and a few words for the drawing.
class WinConditionSign {
  const WinConditionSign(this.symbol, this.text);

  final WinConditionSymbol symbol;

  /// For [WinConditionSymbol.word], the word itself.
  final String text;
}

/// Everything a player at a station needs to know to play it.
class StationGuide {
  const StationGuide({
    required this.title,
    required this.whatToDo,
    required this.items,
    this.description,
    this.distance,
    this.elevatedBasket = false,
    this.ground = StationGround.flat,
    this.obstacle = false,
  });

  /// "S1", or "S1 · Uphill" with the station's own label.
  final String title;

  /// What the player does here, in this round's win condition.
  final String whatToDo;

  /// The admin's own text about the station, if any.
  final String? description;

  /// Distance, putts, points, bonuses and tags: only what applies.
  final List<EventAboutItem> items;

  /// "7 m" in the viewer's unit, or null when the station has no distance.
  final String? distance;

  /// Whether the station is tagged with an elevated basket.
  final bool elevatedBasket;

  /// Uphill or downhill when tagged with one of them.
  final StationGround ground;

  /// Whether the station is tagged with an obstacle.
  final bool obstacle;
}

/// Builds the station guide in score entry.
///
/// Pure logic: no Firebase, no widgets. `standardDistances` is the viewer's
/// distance list in their unit setting.
class StationGuideService {
  const StationGuideService();

  static const String _elevated = 'Elevated';
  static const String _uphill = 'Uphill';
  static const String _downhill = 'Downhill';
  static const String _obstacle = 'Obstacle';

  /// The tags that change the drawing of the station.
  static const List<String> drawingTags = <String>[
    _elevated,
    _uphill,
    _downhill,
    _obstacle,
  ];

  /// [tags] with the [drawingTags] it lacks added.
  static List<String> withDrawingTags(List<String> tags) => <String>[
    ...tags,
    for (final String tag in drawingTags)
      if (!_has(tags, tag)) tag,
  ];

  static bool _has(List<String> tags, String tag) =>
      tags.any((String t) => t.trim().toLowerCase() == tag.toLowerCase());

  /// Tagged with both directions says neither.
  static StationGround _ground(List<String> tags) =>
      switch ((_has(tags, _uphill), _has(tags, _downhill))) {
        (true, false) => StationGround.uphill,
        (false, true) => StationGround.downhill,
        _ => StationGround.flat,
      };

  /// The sign for the round's win condition. Null for a Score without a
  /// clock, the ordinary way to play.
  WinConditionSign? winConditionSign(FormatConfig cfg) {
    if (cfg.stations.isEmpty) return null;
    switch (cfg.roundEnd) {
      case RoundEnd.allStations:
        if (cfg.isTimeLimit) {
          return WinConditionSign(
            WinConditionSymbol.hourglass,
            FormatConfig.timeLimitLabel(cfg.timeLimitSeconds),
          );
        }
        return cfg.isScoreTiesOnTime
            ? const WinConditionSign(
                WinConditionSymbol.stopwatch,
                'Ties: lowest time',
              )
            : null;
      case RoundEnd.targetScore:
        return WinConditionSign(
          WinConditionSymbol.bullseye,
          cfg.isExactTarget
              ? 'Exactly ${cfg.targetScore}'
              : 'First to ${cfg.targetScore}',
        );
      case RoundEnd.survival:
        return cfg.usesWord && cfg.horseWord.isNotEmpty
            ? WinConditionSign(WinConditionSymbol.word, cfg.horseWord)
            : WinConditionSign(
                WinConditionSymbol.heart,
                cfg.lives == 1 ? '1 life' : '${cfg.lives} lives',
              );
      case RoundEnd.time:
        return WinConditionSign(
          WinConditionSymbol.stopwatch,
          cfg.missPenaltySeconds == 0
              ? 'Lowest time'
              : 'Lowest time, miss +${cfg.missPenaltySeconds} s',
        );
      case RoundEnd.gauntlet:
        final int last = cfg.stations.length;
        return WinConditionSign(
          WinConditionSymbol.steps,
          last == 1
              ? 'Clear S1'
              : 'Reach S$last${cfg.gauntletThereAndBack ? ' and back' : ''}',
        );
    }
  }

  /// Guide to station [index] (0 = S1). [sequence] is the page played, which
  /// sets the distance in a Survival that steps it up every time. A
  /// [tieBreak] has the station's putts and points per make, nothing else.
  StationGuide guide(
    FormatConfig cfg,
    int index,
    List<String> standardDistances, {
    int? sequence,
    bool tieBreak = false,
  }) {
    final StationDef base = cfg.stations[index];
    final StationDef played =
        cfg.isIncreasingSurvival && !tieBreak && sequence != null
        ? cfg.stationAtSequence(sequence)
        : base;
    final String? distance = cfg.stationDistanceText(played, standardDistances);
    return StationGuide(
      title: EventAboutService.stationTitle(base, index),
      whatToDo: _whatToDo(cfg, base, distance, tieBreak),
      description: base.description,
      distance: distance,
      elevatedBasket: _has(base.tags, _elevated),
      ground: _ground(base.tags),
      obstacle: _has(base.tags, _obstacle),
      items: <EventAboutItem>[
        if (distance != null)
          EventAboutItem(
            'Distance',
            distance,
            note: cfg.isIncreasingSurvival && !tieBreak
                ? 'Longer every time the station is played.'
                : null,
          ),
        EventAboutItem(
          'Putts',
          cfg.isLosePutts && !tieBreak ? 'All you have left' : '${base.putts}',
        ),
        // Survival, Time and Gauntlet are not played for points.
        if (!cfg.onePointPerHit) ..._points(cfg, index, tieBreak),
        if (base.tags.isNotEmpty) EventAboutItem('Tags', base.tags.join(', ')),
      ],
    );
  }

  static String _whatToDo(
    FormatConfig cfg,
    StationDef s,
    String? distance,
    bool tieBreak,
  ) {
    final String from = distance == null ? '' : ' from $distance';
    final String take = 'Take ${_count(s.putts, 'putt')}$from.';
    if (tieBreak) return 'Tie-break on the last station. $take';
    switch (cfg.roundEnd) {
      case RoundEnd.allStations:
        if (cfg.isByMakes) {
          return '$take The number you make decides your next station.';
        }
        if (cfg.isTimeLimit) {
          return '$take Putts released before time runs out count.';
        }
        return take;
      case RoundEnd.targetScore:
        return cfg.isExactTarget
            ? '$take Close to the target you may get fewer putts.'
            : take;
      case RoundEnd.survival:
        final String cost = cfg.usesWord
            ? 'Every miss is a letter of ${cfg.horseWord}.'
            : 'Every miss costs a life.';
        return switch (cfg.survivalPutting) {
          SurvivalPutting.fixedPutts => '$take $cost',
          SurvivalPutting.makeAll =>
            'Keep putting$from until you have made ${s.putts}. $cost',
          SurvivalPutting.losePutts =>
            'Take every putt you have left$from. The ones you miss are gone '
                'next time.',
        };
      case RoundEnd.time:
        return cfg.missPenaltySeconds == 0
            ? '$take Be quick: lowest time wins.'
            : '$take Be quick, but every miss adds '
                  '${_count(cfg.missPenaltySeconds, 'second')}.';
      case RoundEnd.gauntlet:
        final int needed = cfg.gauntletMakesNeeded(s);
        return needed >= s.putts
            ? '$take Make ${s.putts == 1 ? 'it' : 'them all'} to clear the '
                  'station.'
            : '$take Make at least $needed to clear the station.';
    }
  }

  static List<EventAboutItem> _points(
    FormatConfig cfg,
    int index,
    bool tieBreak,
  ) {
    final StationDef s = cfg.stations[index];
    if (tieBreak) {
      // As scored: at least one point per make, and no bonuses.
      return <EventAboutItem>[
        EventAboutItem('Points per make', '${s.weight <= 0 ? 1 : s.weight}'),
      ];
    }
    final StationPointsRules p = s.points;
    final bool escalating = p.scoring == StationScoring.escalating;
    // The putts at the buzzer can be fewer than the station's, so a time
    // limit has no bonuses.
    final bool bonuses = p.bonusesAllowed && !cfg.isTimeLimit;
    return <EventAboutItem>[
      if (escalating)
        EventAboutItem(
          'Points per make',
          'Escalating',
          note: s.putts > 1
              ? '1st make ${_count(s.weight, 'point')}, 2nd make '
                    '${s.weight * 2}, and so on.'
              : null,
        )
      else
        EventAboutItem('Points per make', '${s.weight}'),
      if (bonuses && p.firstBonus.enabled)
        EventAboutItem('First putt made', '+${p.firstBonus.points}'),
      if (bonuses && p.lastBonus.enabled)
        EventAboutItem('Last putt made', '+${p.lastBonus.points}'),
      if (bonuses && p.allBonus.enabled)
        EventAboutItem('Every putt made', '+${p.allBonus.points}'),
      EventAboutItem(
        'Most points here',
        '${cfg.stationPointsAt(index, s.putts, madeMask: (1 << s.putts) - 1)}',
      ),
    ];
  }

  static String _count(int n, String unit) => '$n $unit${n == 1 ? '' : 's'}';
}
