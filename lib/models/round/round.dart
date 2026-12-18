import 'basket_point.dart';

import 'package:material_ui/material_ui.dart';

enum RoundType { casual, weekly, nonPDGA, pdga, custom }

class Round {
  final String id;
  final String uid;

  /// Course and layout identifiers for this round
  final String courseId;
  final String layoutId;
  final String? courseNameSnapshot;
  final String? layoutNameSnapshot;
  final Map<int, int> holeParsSnapshot;
  final int totalParSnapshot;
  final int holeCountSnapshot;

  /// Snapshot of the aim point at the time the round was played
  final Offset? aimPointSnapshot;

  /// If you want to allow the user to skip specifying the type:
  final RoundType? type;

  /// Optional custom type identifier when [type] is [RoundType.custom]
  final String? customTypeId;

  /// The round must have a start time, but no guaranteed end time
  final DateTime startTime;
  final DateTime? endTime;

  /// If you don’t have totalPutts or totalHits yet, default to 0
  /// (not strictly required, but it’s nice to have default values)
  final int totalPutts;
  final int totalHits;

  /// totalScore might be unknown if the user doesn’t enter it
  final int? totalScore;

  final bool isFinished;

  /// The putts map is optional if we allow an “empty” round
  /// or a round that is partially filled
  final Map<int, List<RoundPutt>>? putts;

  /// Optional per-hole score when no putts were recorded.
  final Map<int, PuttFor>? scores;

  Round({
    required this.id,
    required this.uid,
    required this.courseId,
    required this.layoutId,
    this.courseNameSnapshot,
    this.layoutNameSnapshot,
    required this.holeParsSnapshot,
    required this.totalParSnapshot,
    required this.holeCountSnapshot,
    this.aimPointSnapshot,
    this.type = RoundType.casual,
    this.customTypeId,
    required this.startTime,
    this.endTime,
    this.totalPutts = 0,
    this.totalHits = 0,
    this.totalScore,
    this.isFinished = false,
    this.putts,
    this.scores,
  });
}

extension RoundCopyWith on Round {
  Round copyWith({
    String? id,
    String? uid,
    String? courseId,
    String? layoutId,
    String? courseNameSnapshot,
    String? layoutNameSnapshot,
    Map<int, int>? holeParsSnapshot,
    int? totalParSnapshot,
    int? holeCountSnapshot,
    Offset? aimPointSnapshot,
    RoundType? type,
    String? customTypeId,
    DateTime? startTime,
    DateTime? endTime,
    int? totalPutts,
    int? totalHits,
    int? totalScore,
    bool? isFinished,
    Map<int, List<RoundPutt>>? putts,
    Map<int, PuttFor>? scores,
  }) {
    return Round(
      id: id ?? this.id,
      uid: uid ?? this.uid,
      courseId: courseId ?? this.courseId,
      layoutId: layoutId ?? this.layoutId,
      courseNameSnapshot: courseNameSnapshot ?? this.courseNameSnapshot,
      layoutNameSnapshot: layoutNameSnapshot ?? this.layoutNameSnapshot,
      holeParsSnapshot: holeParsSnapshot ?? this.holeParsSnapshot,
      totalParSnapshot: totalParSnapshot ?? this.totalParSnapshot,
      holeCountSnapshot: holeCountSnapshot ?? this.holeCountSnapshot,
      aimPointSnapshot: aimPointSnapshot ?? this.aimPointSnapshot,
      type: type ?? this.type,
      customTypeId: customTypeId ?? this.customTypeId,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      totalPutts: totalPutts ?? this.totalPutts,
      totalHits: totalHits ?? this.totalHits,
      totalScore: totalScore ?? this.totalScore,
      isFinished: isFinished ?? this.isFinished,
      putts: putts ?? this.putts,
      scores: scores ?? this.scores,
    );
  }
}

enum Stance { straddle, staggered, knee, jump, step }

enum Style { spin, push, spinPush, scuba, turbo }

enum WindDirection { headwind, tailwind, leftToRight, rightToLeft }

enum Elevation { uphill, downhill, elevatedBasket }

enum TensionLevel { relaxed, loose, composed, tense, locked, shaking }

extension TensionLevelExtension on TensionLevel {
  String get label => _labelize(name);
  String get tooltip {
    switch (this) {
      case TensionLevel.relaxed:
        return 'Effortless, fluid motion';
      case TensionLevel.loose:
        return 'Light engagement, no resistance';
      case TensionLevel.composed:
        return 'You feel the tension, but it\u2019s under control';
      case TensionLevel.tense:
        return 'Noticeable tightness creeping into stroke';
      case TensionLevel.locked:
        return 'Muscles stiff, difficult to move freely';
      case TensionLevel.shaking:
        return 'Uncontrollable tension or physical shaking';
    }
  }

  IconData get icon {
    switch (this) {
      case TensionLevel.relaxed:
        return Icons.self_improvement;
      case TensionLevel.loose:
        return Icons.accessibility_new;
      case TensionLevel.composed:
        return Icons.sentiment_satisfied;
      case TensionLevel.tense:
        return Icons.sentiment_dissatisfied;
      case TensionLevel.locked:
        return Icons.do_not_disturb_on;
      case TensionLevel.shaking:
        return Icons.warning;
    }
  }
}

enum Obstacle { left, right, lowCeiling, puttOver, blocked, deathPutt }

enum Footing { uneven }

String _labelize(String name) {
  final StringBuffer spacedBuffer = StringBuffer();
  for (int i = 0; i < name.length; i++) {
    final String ch = name[i];
    final bool isUpper = ch.toUpperCase() == ch && ch.toLowerCase() != ch;
    if (i > 0 && isUpper) {
      spacedBuffer.write(' ');
    }
    spacedBuffer.write(ch.toLowerCase());
  }
  final String spaced = spacedBuffer.toString();
  return '${spaced[0].toUpperCase()}${spaced.substring(1)}';
}

extension StanceX on Stance {
  String get label => _labelize(name);
  String get tooltip => label;
  IconData get icon {
    switch (this) {
      case Stance.straddle:
        return Icons.accessibility_new;
      case Stance.staggered:
        return Icons.directions_walk;
      case Stance.knee:
        return Icons.accessibility;
      case Stance.jump:
        return Icons.arrow_upward;
      case Stance.step:
        return Icons.directions_run;
    }
  }
}

extension StyleX on Style {
  String get label => _labelize(name);
  String get tooltip => label;
  IconData get icon {
    switch (this) {
      case Style.spin:
        return Icons.sync;
      case Style.push:
        return Icons.call_made;
      case Style.spinPush:
        return Icons.cached;
      case Style.scuba:
        return Icons.water;
      case Style.turbo:
        return Icons.speed;
    }
  }
}

extension WindDirectionX on WindDirection {
  String get label => _labelize(name);
  String get tooltip => label;
  IconData get icon {
    switch (this) {
      case WindDirection.headwind:
        return Icons.south;
      case WindDirection.tailwind:
        return Icons.north;
      case WindDirection.leftToRight:
        return Icons.east;
      case WindDirection.rightToLeft:
        return Icons.west;
    }
  }
}

extension ElevationX on Elevation {
  String get label => _labelize(name);
  String get tooltip => label;
  IconData get icon {
    switch (this) {
      case Elevation.uphill:
        return Icons.trending_up;
      case Elevation.downhill:
        return Icons.trending_down;
      case Elevation.elevatedBasket:
        return Icons.arrow_upward;
    }
  }
}

extension ObstacleX on Obstacle {
  String get label => _labelize(name);
  String get tooltip => label;
  IconData get icon {
    switch (this) {
      case Obstacle.left:
        return Icons.chevron_left;
      case Obstacle.right:
        return Icons.chevron_right;
      case Obstacle.lowCeiling:
        return Icons.expand_less;
      case Obstacle.puttOver:
        return Icons.expand_more;
      case Obstacle.blocked:
        return Icons.block;
      case Obstacle.deathPutt:
        return Icons.dangerous;
    }
  }
}

extension FootingX on Footing {
  String get label => _labelize(name);
  String get tooltip => label;
  IconData get icon => Icons.terrain;
}

enum PuttFor {
  ace, // Hole-in-one
  albatross,
  eagle,
  birdie,
  par,
  bogey,
  doubleBogey,
  tripleBogey,
  parPlus4,
  parPlus5,
  parPlus6,
  parPlus7,
  parPlus8,
  parPlus9,
  parPlus10,
  parPlus11,
  parPlus12,
  other,
}

extension PuttForExtension on PuttFor {
  String get label {
    switch (this) {
      case PuttFor.parPlus4:
      case PuttFor.parPlus5:
      case PuttFor.parPlus6:
      case PuttFor.parPlus7:
      case PuttFor.parPlus8:
      case PuttFor.parPlus9:
      case PuttFor.parPlus10:
      case PuttFor.parPlus11:
      case PuttFor.parPlus12:
        // Strip the 'parPlus' prefix for cleaner labels like '+4'
        final diff = index - PuttFor.par.index;
        return '+$diff';
      default:
        return _labelize(name);
    }
  }

  String get tooltip => label;

  /// Label including stroke count for the given [par].
  String labelWithPar(int par) => '$label (${strokesForPar(par)})';

  /// Convenience to get the next score state after a miss.
  /// Defaults to [PuttFor.other] when exceeding known values.
  PuttFor get next {
    const values = PuttFor.values;
    final idx = values.indexOf(this);
    if (idx < values.length - 1) {
      return values[idx + 1];
    }
    return PuttFor.other;
  }

  /// Calculate the stroke count for a hole with the given [par].
  int strokesForPar(int par) {
    switch (this) {
      case PuttFor.ace:
        return 1;
      case PuttFor.albatross:
        return par - 3;
      default:
        final diff = index - PuttFor.par.index;
        return par + diff;
    }
  }
}

/// Compute valid [PuttFor] options for a hole with the given [par].
List<PuttFor> validPuttFors(int par) {
  final result = <PuttFor>[];
  final seen = <int>{};
  for (final pf in PuttFor.values) {
    final strokes = pf.strokesForPar(par);
    if (strokes < 1) continue;
    if (seen.add(strokes)) {
      result.add(pf);
    }
  }
  return result;
}

class RoundPutt {
  /// The distance index (e.g. 0=Tap-in, 1=1-2m, etc.) – presumably required
  final int dstIndex;

  /// The hole number the user is putting on. Required if you always know it.
  final int courseHole;

  /// If you strictly need to track if the putt hit or not
  final bool hit;

  /// Optional: if the parent Round doesn’t have a course,
  /// we can also skip specifying courseId
  final String? courseId;

  /// Optional stance. (Defaults to null if user didn't specify.)
  final Stance? stance;

  /// Optional putter name the user might pick (could be MVP Ion, etc.)
  final String? putter;

  /// Optional style
  final Style? style;

  /// Optional wind
  final WindDirection? wind;

  /// Optional elevation
  final Elevation? elevation;

  /// Optional tension level of the putt
  final TensionLevel? tension;

  /// Optional obstacle affecting the putt
  final Obstacle? obstacle;

  /// Optional footing condition
  final Footing? footing;

  /// “hitPoint” or “missPoint” can be used depending on “hit”
  final BasketPoint? hitPoint;
  final BasketPoint? missPoint;

  /// Raw normalized coordinates for the hit/miss location (0..1).
  final double? hitX;
  final double? hitY;
  final double? missX;
  final double? missY;

  /// The score the putt is attempting. Cannot be null.
  final PuttFor puttFor;

  RoundPutt({
    required this.dstIndex,
    required this.courseHole,
    required this.hit,
    this.courseId,
    this.stance,
    this.putter,
    this.style,
    this.wind,
    this.elevation,
    this.tension,
    this.obstacle,
    this.footing,
    this.hitPoint,
    this.missPoint,
    this.hitX,
    this.hitY,
    this.missX,
    this.missY,
    required this.puttFor,
  });
}
