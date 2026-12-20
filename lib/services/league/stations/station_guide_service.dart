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

/// The putts at a station as a row of putters, with what each make is
/// worth, the bonuses and the most points the station gives.
class PuttRow {
  const PuttRow({
    required this.values,
    this.firstBonus,
    this.lastBonus,
    this.allBonus,
    this.max,
  });

  /// One per putt: what a make is worth, or empty when not played for
  /// points.
  final List<String> values;
  final int? firstBonus;
  final int? lastBonus;
  final int? allBonus;

  /// Most points at the station, or null when not played for points.
  final int? max;

  int get putts => values.length;
}

/// Where a Gauntlet attempt takes the player.
enum GauntletMove { onward, finish, stay, back, toStart }

/// One outcome of a Gauntlet attempt: [made] putters to show as made and
/// what happens, such as "2 or more: on to S4".
class GauntletRule {
  const GauntletRule({
    required this.made,
    required this.move,
    required this.text,
  });

  final int made;
  final GauntletMove move;
  final String text;
}

/// A line under the putters about what the numbers don't say, with the
/// win condition's symbol when it has one.
class StationNote {
  const StationNote(this.text, {this.symbol});

  final String text;
  final WinConditionSymbol? symbol;
}

/// Everything a player at a station needs to know to play it.
class StationGuide {
  const StationGuide({
    required this.title,
    required this.putts,
    this.gauntletRules = const <GauntletRule>[],
    this.notes = const <StationNote>[],
    this.items = const <EventAboutItem>[],
    this.description,
    this.distance,
    this.elevatedBasket = false,
    this.ground = StationGround.flat,
    this.obstacle = false,
  });

  /// "S1", or "S1 · Uphill" with the station's own label.
  final String title;

  /// The putts, with their points when played for points.
  final PuttRow putts;

  /// Gauntlet: what it takes to move on, and when the player goes back.
  final List<GauntletRule> gauntletRules;

  final List<StationNote> notes;

  /// The admin's own text about the station, if any.
  final String? description;

  /// The tags the drawing doesn't show.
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
  ///
  /// The distance is in the drawing, so nothing here repeats it.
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
    final List<String> otherTags = <String>[
      for (final String tag in base.tags)
        if (!drawingTags.any((String d) => _has(<String>[tag], d))) tag.trim(),
    ];
    return StationGuide(
      title: EventAboutService.stationTitle(base, index),
      putts: _puttRow(cfg, index, tieBreak),
      gauntletRules: cfg.roundEnd == RoundEnd.gauntlet && !tieBreak
          ? gauntletRules(cfg, index)
          : const <GauntletRule>[],
      notes: _notes(cfg, tieBreak),
      description: base.description,
      distance: cfg.stationDistanceText(played, standardDistances),
      elevatedBasket: _has(base.tags, _elevated),
      ground: _ground(base.tags),
      obstacle: _has(base.tags, _obstacle),
      items: <EventAboutItem>[
        if (otherTags.isNotEmpty) EventAboutItem('Tags', otherTags.join(', ')),
      ],
    );
  }

  static PuttRow _puttRow(FormatConfig cfg, int index, bool tieBreak) {
    final StationDef s = cfg.stations[index];
    // Lose missed putts: each player has their own putts left, one per
    // life, so there is no one number to draw.
    if (cfg.isLosePutts && !tieBreak) return const PuttRow(values: <String>[]);
    // Survival, Time and Gauntlet are not played for points.
    if (cfg.onePointPerHit) {
      return PuttRow(values: List<String>.filled(s.putts, ''));
    }
    if (tieBreak) {
      // As scored: at least one point per make, and no bonuses.
      final int w = s.weight <= 0 ? 1 : s.weight;
      return PuttRow(
        values: List<String>.filled(s.putts, '$w'),
        max: w * s.putts,
      );
    }
    final StationPointsRules p = s.points;
    final bool escalating = p.scoring == StationScoring.escalating;
    // The putts at the buzzer can be fewer than the station's, so a time
    // limit has no bonuses.
    final bool bonuses = p.bonusesAllowed && !cfg.isTimeLimit;
    int? bonus(StationBonus b) => bonuses && b.enabled ? b.points : null;
    return PuttRow(
      values: <String>[
        for (int k = 1; k <= s.putts; k++)
          '${escalating ? s.weight * k : s.weight}',
      ],
      firstBonus: bonus(p.firstBonus),
      lastBonus: bonus(p.lastBonus),
      allBonus: bonus(p.allBonus),
      max: cfg.stationPointsAt(index, s.putts, madeMask: (1 << s.putts) - 1),
    );
  }

  static List<StationNote> _notes(FormatConfig cfg, bool tieBreak) {
    if (tieBreak) {
      return const <StationNote>[StationNote('Tie-break on the last station.')];
    }
    switch (cfg.roundEnd) {
      case RoundEnd.allStations:
        return <StationNote>[
          if (cfg.isByMakes)
            const StationNote('What you make decides your next station.'),
          if (cfg.isTimeLimit)
            const StationNote(
              'Putts released before time runs out count.',
              symbol: WinConditionSymbol.hourglass,
            ),
        ];
      case RoundEnd.targetScore:
        return <StationNote>[
          if (cfg.isExactTarget)
            const StationNote(
              'Close to the target you may get fewer putts.',
              symbol: WinConditionSymbol.bullseye,
            ),
        ];
      case RoundEnd.survival:
        return <StationNote>[
          switch (cfg.survivalPutting) {
            SurvivalPutting.losePutts => const StationNote(
              'One putt per life left. A missed putt is gone next time.',
              symbol: WinConditionSymbol.heart,
            ),
            _ when cfg.usesWord => const StationNote('A miss is a letter.'),
            _ => const StationNote(
              'A miss costs a life.',
              symbol: WinConditionSymbol.heart,
            ),
          },
          if (cfg.survivalPutting == SurvivalPutting.makeAll)
            const StationNote('Keep putting until you have made them all.'),
          if (cfg.isIncreasingSurvival)
            const StationNote('Longer every time the station is played.'),
        ];
      case RoundEnd.time:
        return <StationNote>[
          StationNote(
            cfg.missPenaltySeconds == 0
                ? 'Be quick.'
                : 'Be quick, but every miss costs time.',
            symbol: WinConditionSymbol.stopwatch,
          ),
        ];
      case RoundEnd.gauntlet:
        return const <StationNote>[];
    }
  }

  /// What each number of makes at Gauntlet station [index] leads to, most
  /// makes first, with makes that lead to the same place on one line. A
  /// there-and-back round can be played in either direction, so it names
  /// no station it can't know.
  List<GauntletRule> gauntletRules(FormatConfig cfg, int index) {
    final StationDef s = cfg.stations[index];
    final int putts = s.putts;
    final int need = cfg.gauntletMakesNeeded(s);
    final int top = cfg.stations.length - 1;
    final bool both = cfg.gauntletThereAndBack;
    String st(int i) => 'S${i + 1}';

    (GauntletMove, String) outcome(int made) {
      if (made >= need) {
        if (index == top && (!both || top == 0)) {
          return (GauntletMove.finish, 'done');
        }
        if (index == top) {
          return (GauntletMove.onward, 'turn back to ${st(top - 1)}');
        }
        if (both) return (GauntletMove.onward, 'on to the next station');
        return (GauntletMove.onward, 'on to ${st(index + 1)}');
      }
      final GauntletMiss rule = cfg.gauntletAfterMiss;
      if (made == 0 && rule == GauntletMiss.backToStart && index > 0) {
        return (GauntletMove.toStart, 'back to S1');
      }
      if ((made == 0 && rule == GauntletMiss.backOne) ||
          (made == 1 && rule == GauntletMiss.backToStart)) {
        if (both) return (GauntletMove.back, 'back one station');
        if (index > 0) return (GauntletMove.back, 'back to ${st(index - 1)}');
      }
      return (GauntletMove.stay, 'try ${st(index)} again');
    }

    // Runs of makes, from all made down to none, with the same outcome.
    final List<(int, int, GauntletMove, String)> runs =
        <(int, int, GauntletMove, String)>[];
    for (int made = putts; made >= 0; made--) {
      final (GauntletMove move, String text) = outcome(made);
      if (runs.isNotEmpty && runs.last.$4 == text) {
        final (int _, int hi, GauntletMove m, String t) = runs.last;
        runs.last = (made, hi, m, t);
      } else {
        runs.add((made, made, move, text));
      }
    }
    return <GauntletRule>[
      for (final (int i, (int lo, int hi, GauntletMove move, String text))
          in runs.indexed)
        GauntletRule(
          // A clearing line shows the fewest makes that do it, the others
          // the most.
          made: hi >= need ? lo : hi,
          move: move,
          text: '${_makes(lo, hi, putts, last: i == runs.length - 1)}: $text',
        ),
    ];
  }

  static String _makes(int lo, int hi, int putts, {required bool last}) {
    if (lo == hi) {
      if (hi == putts) return putts == 1 ? 'Make it' : 'Make all $putts';
      if (hi == 0) return putts == 1 ? 'Miss' : 'Miss all';
      return 'Make $hi';
    }
    if (hi == putts) return '$lo or more';
    if (lo == 0) return last ? 'Otherwise' : 'Make $hi or fewer';
    return 'Make $lo to $hi';
  }
}
