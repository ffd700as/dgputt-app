import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// A function that turns a distanceIndex into a UI label, e.g. "5 m" or "16 ft".
typedef DistanceLabeler = String Function(int distanceIndex);

/// Immutable definition of a single station/target in a stationed format.
@immutable
class StationDef {
  static const Object _unset = Object();

  /// Most putts a station can have. The score buttons fit up to 10.
  static const int maxPutts = 10;

  /// Longest [description] an admin can write.
  static const int maxDescriptionLength = 300;

  /// Where [description] sits in [metadata]. Kept there because app versions
  /// from before it existed save [metadata] unchanged, so they don't drop it.
  static const String _descriptionKey = 'description';

  /// A fresh station: distance not set, 2 putts, 1 point per make.
  static const StationDef blank = StationDef(
    key: '',
    distanceIndex: -1,
    putts: 2,
    weight: 1,
    metadata: {},
  );

  /// Stable id for this station within the format (e.g. "s1", "s2").
  final String key;

  /// Index into the distance table (>= 0). Use -1 for "Not defined". Null means custom.
  final int? distanceIndex;

  /// Set when the distance is drawn at random each time the station is
  /// putted at: from [distanceIndex] to this one, both included. Only for
  /// games played alone; an event has no draw everyone could share.
  final int? maxDistanceIndex;

  /// The player chooses the distance each time, just before putting at the
  /// station. [distanceIndex] then only holds the place. Only for games
  /// played alone.
  final bool choosesDistance;

  /// Optional explicit label; if set, overrides any distance-based label.
  final String? labelOverride;

  final String? customDistance;

  /// Number of putts to take at this station (> 0).
  final int putts;

  /// Points per made putt at this station (default 1, may be 0 to disable scoring).
  final int weight;

  /// Tags describing this station (Elevated, Obstacle, etc.).
  final List<String> tags;

  /// Optional freeform metadata (lane id, notes, obstacles, etc.).
  final Map<String, dynamic>? metadata;

  /// Fixed or escalating points and the first/last/all bonuses for this
  /// station. Works with [weight], the points per hit.
  final StationPointsRules points;

  const StationDef({
    required this.key,
    required this.putts,
    this.distanceIndex,
    this.maxDistanceIndex,
    this.choosesDistance = false,
    this.labelOverride,
    this.customDistance,
    this.weight = 1,
    this.tags = const <String>[],
    this.metadata,
    this.points = const StationPointsRules(),
  });

  static int? _coerceInt(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is double) return v.round();
    if (v is bool) return v ? 1 : 0;
    if (v is String) return int.tryParse(v);
    return null;
  }

  static String? _coerceString(dynamic v) {
    if (v == null) return null;
    if (v is String) return v;
    return v.toString();
  }

  factory StationDef.fromJson(Map<String, dynamic> json) {
    final String? rawKey = _coerceString(json['key'])?.trim();
    final int putts = (_coerceInt(json['putts']) ?? 2).clamp(1, maxPutts);
    final int? distanceIndex = _coerceInt(json['distanceIndex']);
    final int? maxDistanceIndex = _coerceInt(json['maxDistanceIndex']);
    final String? labelOverride = _coerceString(json['labelOverride'])?.trim();
    final String? customDistance = _coerceString(json['customDistance'])
        ?.trim();
    final int weightRaw = _coerceInt(json['weight']) ?? 1;
    final int weight = weightRaw < 0 ? 0 : weightRaw;
    final List<String> tags =
        (json['tags'] as List?)
            ?.whereType<String>()
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList(growable: false) ??
        const <String>[];

    final Map<String, dynamic> metadata = (json['metadata'] is Map)
        ? Map<String, dynamic>.from(json['metadata'] as Map)
        : <String, dynamic>{};

    final String key = (rawKey == null || rawKey.isEmpty)
        ? 's${DateTime.now().millisecondsSinceEpoch}'
        : rawKey;

    return StationDef(
      key: key,
      distanceIndex: distanceIndex,
      maxDistanceIndex: maxDistanceIndex,
      choosesDistance: json['choosesDistance'] == true,
      labelOverride: (labelOverride == null || labelOverride.isEmpty)
          ? null
          : labelOverride,
      customDistance: (customDistance == null || customDistance.isEmpty)
          ? null
          : customDistance,
      putts: math.max(1, math.min(putts, maxPutts)),
      weight: weight,
      tags: tags,
      metadata: metadata,
      points: StationPointsRules.fromJson(json['points']),
    );
  }

  Map<String, dynamic> toJson() => {
    'key': key,
    'distanceIndex': distanceIndex,
    'maxDistanceIndex': ?maxDistanceIndex,
    if (choosesDistance) 'choosesDistance': true,
    'labelOverride': labelOverride,
    if (customDistance != null) 'customDistance': customDistance,
    'putts': putts,
    'weight': weight,
    if (tags.isNotEmpty) 'tags': tags,
    'metadata': metadata ?? <String, dynamic>{},
    if (!points.isPlain) 'points': points.toJson(),
  };

  /// The admin's short text about the station, or null when there is none.
  String? get description {
    final String text = (_coerceString(metadata?[_descriptionKey]) ?? '')
        .trim();
    return text.isEmpty ? null : text;
  }

  /// This station with [text] as its [description]; blank removes it.
  StationDef withDescription(String? text) {
    final Map<String, dynamic> next = <String, dynamic>{...?metadata};
    final String trimmed = (text ?? '').trim();
    if (trimmed.isEmpty) {
      next.remove(_descriptionKey);
    } else {
      next[_descriptionKey] = trimmed;
    }
    return copyWith(metadata: next);
  }

  /// True if this station uses a standard distance from SettingsProvider.
  bool get isStandard =>
      distanceIndex != null &&
      distanceIndex! >= 0 &&
      (customDistance == null || customDistance!.trim().isEmpty);

  /// Whether the distance is drawn at random, see [maxDistanceIndex].
  bool get isRandom =>
      isStandard && maxDistanceIndex != null && !choosesDistance;

  /// Whether the distance is only known once the station is played.
  bool get hasOpenDistance => isRandom || choosesDistance;

  /// Copy with selective overrides.
  StationDef copyWith({
    String? key,
    Object? distanceIndex = _unset,
    Object? maxDistanceIndex = _unset,
    bool? choosesDistance,
    Object? labelOverride = _unset,
    Object? customDistance = _unset,
    Object? tags = _unset,
    int? putts,
    int? weight,
    Map<String, dynamic>? metadata,
    StationPointsRules? points,
  }) {
    return StationDef(
      key: key ?? this.key,
      distanceIndex: identical(distanceIndex, _unset)
          ? this.distanceIndex
          : distanceIndex as int?,
      maxDistanceIndex: identical(maxDistanceIndex, _unset)
          ? this.maxDistanceIndex
          : maxDistanceIndex as int?,
      choosesDistance: choosesDistance ?? this.choosesDistance,
      labelOverride: identical(labelOverride, _unset)
          ? this.labelOverride
          : (labelOverride as String?),
      customDistance: identical(customDistance, _unset)
          ? this.customDistance
          : (customDistance as String?),
      putts: putts ?? this.putts,
      weight: weight ?? this.weight,
      tags: identical(tags, _unset)
          ? this.tags
          : List<String>.from(
              (tags as List<String>)
                  .map((e) => e.trim())
                  .where((e) => e.isNotEmpty),
            ),
      metadata: metadata ?? this.metadata,
      points: points ?? this.points,
    );
  }
}

/// How a stations format describes distances. Chosen once per format and
/// applies to every station.
enum StationDistanceMode {
  /// Stations have no distance.
  none,

  /// Each station picks an index into the app's standard distance table
  /// (`SettingsProvider.meterDstFull` / `feetDstFull`). Every viewer sees
  /// the label in their own unit setting.
  standard,

  /// Each station has a free-typed number in [FormatConfig.distanceUnit],
  /// picked by the admin. Never converted, so everyone sees the same value.
  custom;

  String get wire => name;

  String get label => switch (this) {
    StationDistanceMode.none => 'Not set',
    StationDistanceMode.standard => 'Standard',
    StationDistanceMode.custom => 'Custom',
  };

  static StationDistanceMode? tryParse(Object? raw) {
    if (raw is! String) return null;
    final String v = raw.trim().toLowerCase();
    for (final StationDistanceMode m in StationDistanceMode.values) {
      if (m.wire == v) return m;
    }
    return null;
  }

  /// Formats saved before the mode existed: custom if any station has a
  /// typed distance, standard if any uses a table index, otherwise none.
  static StationDistanceMode infer(List<StationDef> stations) {
    if (stations.any((s) => (s.customDistance ?? '').trim().isNotEmpty)) {
      return StationDistanceMode.custom;
    }
    if (stations.any((s) => (s.distanceIndex ?? -1) >= 0)) {
      return StationDistanceMode.standard;
    }
    return StationDistanceMode.none;
  }
}

/// When a stations round ends.
enum RoundEnd {
  /// Play every station once (as before).
  allStations,

  /// Play the stations in order, starting again at S1 after the last one,
  /// until the target score is reached or the lap limit runs out.
  targetScore,

  /// Survival: every miss costs a life (a letter of a word, or one of a
  /// number of lives); out of lives knocks a player out after that station.
  /// Stations repeat until one player is left. How the putting works is
  /// [SurvivalPutting]; HORSE is Survival with a word and fixed putts.
  /// Optionally one station whose distance steps up every time it is
  /// played again.
  survival,

  /// Time: every station once, timed; lowest time plus a penalty per
  /// missed putt wins.
  time,

  /// Gauntlet: clear the stations in order, each player on their own, so
  /// players in a group putt from different stations. An attempt is one
  /// station's putts: all made clears it and moves on; a miss does what
  /// [FormatConfig.gauntletAfterMiss] says.
  /// [FormatConfig.gauntletMakesToAdvance] can clear a station with fewer
  /// than all its putts made.
  /// [GauntletRoute] says where it ends. Fewest putts wins. Stations can
  /// be distances (a ladder) or different challenges.
  gauntlet;

  String get label => switch (this) {
    RoundEnd.allStations => 'Score',
    RoundEnd.targetScore => 'Target score',
    RoundEnd.survival => 'Survival',
    RoundEnd.time => 'Time',
    RoundEnd.gauntlet => 'Gauntlet',
  };

  static RoundEnd parse(Object? raw) => switch (raw) {
    'targetScore' => RoundEnd.targetScore,
    // HORSE is now Survival with a word and fixed putts.
    'horse' || 'survival' => RoundEnd.survival,
    'time' => RoundEnd.time,
    'gauntlet' => RoundEnd.gauntlet,
    _ => RoundEnd.allStations,
  };
}

/// How the clock runs in a Time round.
enum TimeMode {
  /// Started at each station and stopped when its score is entered.
  perStation,

  /// Started once at the first station and running until the round is
  /// saved. Groups are off, so one player plays every station in one go.
  continuous;

  String get label => switch (this) {
    TimeMode.perStation => 'Per station',
    TimeMode.continuous => 'Continuous',
  };

  static TimeMode parse(Object? raw) =>
      raw == 'continuous' ? TimeMode.continuous : TimeMode.perStation;
}

/// How a Survival player's lives are shown.
enum SurvivalLivesStyle {
  /// Every miss is a letter of a word (HORSE); spelling it is out.
  word,

  /// A number of lives; every miss costs one.
  count;

  String get label => switch (this) {
    SurvivalLivesStyle.word => 'Word',
    SurvivalLivesStyle.count => 'Lives',
  };

  static SurvivalLivesStyle? tryParse(Object? raw) => switch (raw) {
    'word' => SurvivalLivesStyle.word,
    'count' => SurvivalLivesStyle.count,
    _ => null,
  };
}

/// How a Survival player putts at a station.
enum SurvivalPutting {
  /// The station's putts, once each; every miss costs a life (HORSE).
  fixedPutts,

  /// Keep putting until the station's putts are all made; every miss on
  /// the way costs a life. Entered as misses.
  makeAll,

  /// Putt with every putt you have left; the ones you miss are gone for
  /// the next station. Putts are lives: one station, starting with as
  /// many putts as lives (the games' Rienk mode).
  losePutts;

  String get label => switch (this) {
    SurvivalPutting.fixedPutts => 'Fixed putts',
    SurvivalPutting.makeAll => 'Make every putt',
    SurvivalPutting.losePutts => 'Lose missed putts',
  };

  static SurvivalPutting? tryParse(Object? raw) => switch (raw) {
    'fixedPutts' => SurvivalPutting.fixedPutts,
    'makeAll' => SurvivalPutting.makeAll,
    'losePutts' => SurvivalPutting.losePutts,
    _ => null,
  };
}

/// Where a Score round's players putt from next.
enum StationOrder {
  /// Every station once, in order, the whole group together (as before).
  inOrder,

  /// Each player on their own: the makes in an attempt pick the next
  /// station, S1 for none made up to the last for all made. Everyone
  /// starts on the last station and plays a set number of attempts. JYLY
  /// is this with 5 putts and stations from 5 to 10 m.
  byMakes;

  String get label => switch (this) {
    StationOrder.inOrder => 'In order',
    StationOrder.byMakes => 'By makes',
  };

  static StationOrder parse(Object? raw) =>
      raw == 'byMakes' ? StationOrder.byMakes : StationOrder.inOrder;
}

/// What an attempt that doesn't clear the station does in a Gauntlet.
enum GauntletMiss {
  /// Stay on the station, whatever was made.
  tryAgain,

  /// None made: back one station. Some made but not enough: stay.
  backOne,

  /// None made: back to the start (S1, climbing). Exactly one made: back
  /// one station. More than one but not enough: stay.
  backToStart;

  String get label => switch (this) {
    GauntletMiss.tryAgain => 'Try again',
    GauntletMiss.backOne => 'Back one on a full miss',
    GauntletMiss.backToStart => 'Back to start',
  };

  /// Saved value, or the step-back switch it replaced.
  static GauntletMiss parse(
    Object? raw, {
    Object? legacyStepBack,
  }) => switch (raw) {
    'tryAgain' => GauntletMiss.tryAgain,
    'backOne' => GauntletMiss.backOne,
    'backToStart' => GauntletMiss.backToStart,
    _ => legacyStepBack == false ? GauntletMiss.tryAgain : GauntletMiss.backOne,
  };
}

/// Where a Gauntlet ends.
enum GauntletRoute {
  /// Clear S1 to the last station; clearing the last one finishes.
  oneWay,

  /// Up to the last station and back down; clearing S1 on the way down
  /// finishes.
  thereAndBack;

  String get label => switch (this) {
    GauntletRoute.oneWay => 'One way',
    GauntletRoute.thereAndBack => 'There and back',
  };

  static GauntletRoute parse(Object? raw) =>
      raw == 'thereAndBack' ? GauntletRoute.thereAndBack : GauntletRoute.oneWay;
}

/// Where a player stands in a Gauntlet after their attempts.
typedef GauntletState = ({
  /// Station they putt from next (0 = S1), or S1 once done.
  int station,

  /// Still climbing: not yet cleared the top station.
  bool goingUp,

  /// Attempts fully entered in a row from the start.
  int attempts,

  /// Putts taken over those attempts: the score, fewer is better.
  int putts,

  /// Putts made over those attempts.
  int made,

  /// Attempt (1-based) that finished the route, or null.
  int? finishedAt,

  /// Not finished after the most attempts allowed: the round is over.
  bool outOfAttempts,
});

/// Where a player stands in a target-score round.
@immutable
class TargetProgress {
  const TargetProgress({
    required this.points,
    required this.entered,
    required this.reachedAt,
    required this.maxSequences,
    this.eliminatedAt,
    this.misses = 0,
  });

  /// HORSE: station the player spelled the word on and was knocked out
  /// after (1-based), or null while still in.
  final int? eliminatedAt;

  /// HORSE: putts missed so far, one letter each.
  final int misses;

  bool get eliminated => eliminatedAt != null;

  /// Station the player stops after: target reached, or knocked out.
  int? get stopAt => reachedAt ?? eliminatedAt;

  /// Points from the stations played so far.
  final int points;

  /// Stations played in a row from the start (fully entered).
  final int entered;

  /// Stations played when the target was reached (1-based), or null.
  final int? reachedAt;

  /// Stations allowed in the round: stations x max laps, or fewer once the
  /// round has ended on someone in the event reaching the target.
  final int maxSequences;

  bool get reached => reachedAt != null;

  /// Round over: target reached, knocked out, or every allowed station
  /// played.
  bool get complete => stopAt != null || entered >= maxSequences;

  /// Stations this player has to show: up to the one they stopped on,
  /// otherwise the next one to play (within the lap limit).
  int get stationsToShow =>
      stopAt ?? (entered >= maxSequences ? maxSequences : entered + 1);

  /// True when the player is done before station sequence [index], so
  /// nothing more is entered for them from there.
  bool isDoneBefore(int index) => complete && index >= (stopAt ?? entered);
}

/// How made putts at a station turn into points.
enum StationScoring {
  /// Every make is worth the station's points per hit.
  fixed,

  /// The Nth make at a station is worth N x the station's points per hit,
  /// so with 1 point: 1, 2, 3 made = 1, 3, 6 points. Counted by number made;
  /// misses don't reset it.
  escalating;

  String get label => switch (this) {
    StationScoring.fixed => 'Fixed',
    StationScoring.escalating => 'Escalating',
  };

  static StationScoring parse(Object? raw) =>
      raw == 'escalating' ? StationScoring.escalating : StationScoring.fixed;
}

/// One optional bonus: a fixed number of points added on top of the
/// station's points when earned.
@immutable
class StationBonus {
  const StationBonus({this.enabled = false, this.points = 1});

  final bool enabled;
  final int points;

  /// Points added when the bonus is earned; 0 when switched off.
  int get extra => enabled ? points : 0;

  StationBonus copyWith({bool? enabled, int? points}) => StationBonus(
    enabled: enabled ?? this.enabled,
    points: points ?? this.points,
  );

  /// Reads a saved bonus, snapping its points to the nearest of [choices]
  /// (falling back to [fallback] when none is saved).
  factory StationBonus.fromJson(
    Object? raw, {
    required List<int> choices,
    required int fallback,
  }) {
    if (raw is! Map) return StationBonus(points: fallback);
    final int? saved = (raw['points'] as num?)?.toInt();
    int value = fallback;
    if (saved != null) {
      value = choices.reduce(
        (a, b) => (saved - a).abs() <= (saved - b).abs() ? a : b,
      );
    }
    return StationBonus(enabled: raw['enabled'] == true, points: value);
  }

  Map<String, dynamic> toJson() => {'enabled': enabled, 'points': points};
}

/// Format-wide points rules. Each station still sets its own points per
/// hit ([StationDef.weight]); these decide how makes and bonuses use it.
@immutable
class StationPointsRules {
  const StationPointsRules({
    this.scoring = StationScoring.fixed,
    this.firstBonus = const StationBonus(),
    this.lastBonus = const StationBonus(),
    this.allBonus = const StationBonus(points: 5),
  });

  /// Points the first- and last-putt bonuses can be set to.
  static const List<int> puttBonusChoices = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10];

  /// Points the made-every-putt bonus can be set to.
  static const List<int> allBonusChoices = [
    5,
    10,
    15,
    20,
    25,
    30,
    35,
    40,
    45,
    50,
  ];

  final StationScoring scoring;

  /// Making the first putt at a station.
  final StationBonus firstBonus;

  /// Making the last putt at a station.
  final StationBonus lastBonus;

  /// Making every putt at a station.
  final StationBonus allBonus;

  /// Bonuses only apply with fixed scoring; escalating stations ignore any
  /// that are stored.
  bool get bonusesAllowed => scoring == StationScoring.fixed;

  /// True when scoring needs to know which putts were made, not just how
  /// many, so register score asks about the first and last putt.
  bool get needsPuttOrder =>
      bonusesAllowed && (firstBonus.enabled || lastBonus.enabled);

  bool get isPlain =>
      scoring == StationScoring.fixed &&
      !firstBonus.enabled &&
      !lastBonus.enabled &&
      !allBonus.enabled;

  StationPointsRules copyWith({
    StationScoring? scoring,
    StationBonus? firstBonus,
    StationBonus? lastBonus,
    StationBonus? allBonus,
  }) => StationPointsRules(
    scoring: scoring ?? this.scoring,
    firstBonus: firstBonus ?? this.firstBonus,
    lastBonus: lastBonus ?? this.lastBonus,
    allBonus: allBonus ?? this.allBonus,
  );

  factory StationPointsRules.fromJson(Object? raw) {
    if (raw is! Map) return const StationPointsRules();
    return StationPointsRules(
      scoring: StationScoring.parse(raw['scoring']),
      firstBonus: StationBonus.fromJson(
        raw['firstBonus'],
        choices: puttBonusChoices,
        fallback: 1,
      ),
      lastBonus: StationBonus.fromJson(
        raw['lastBonus'],
        choices: puttBonusChoices,
        fallback: 1,
      ),
      allBonus: StationBonus.fromJson(
        raw['allBonus'],
        choices: allBonusChoices,
        fallback: 5,
      ),
    );
  }

  Map<String, dynamic> toJson() => {
    'scoring': scoring.name,
    'firstBonus': firstBonus.toJson(),
    'lastBonus': lastBonus.toJson(),
    'allBonus': allBonus.toJson(),
  };

  /// Points for one station.
  ///
  /// [hits] made out of [putts], each make worth [weight] (escalating: the
  /// Nth make is worth N x [weight]). [madeMask] says which putts were made
  /// (bit 0 = first); without it the first/last bonuses can't apply.
  int stationPoints({
    required int hits,
    required int putts,
    required int weight,
    int? madeMask,
  }) {
    final int w = weight < 0 ? 0 : weight;
    final int h = hits.clamp(0, putts < 0 ? 0 : putts);
    if (h == 0) return 0;

    final int base = scoring == StationScoring.escalating
        ? w * h * (h + 1) ~/ 2
        : w * h;
    if (!bonusesAllowed) return base;
    int total = base;

    if (h == putts) total += allBonus.extra;

    if (madeMask != null && putts > 0) {
      if (madeMask & 1 != 0) total += firstBonus.extra;
      if (madeMask & (1 << (putts - 1)) != 0) {
        total += lastBonus.extra;
      }
    }
    return total;
  }
}

/// Number of made putts in a [StationPointsRules.stationPoints] mask.
int madeCount(int mask) {
  int n = 0;
  int m = mask;
  while (m > 0) {
    n += m & 1;
    m >>= 1;
  }
  return n;
}

/// Immutable, data-driven format for “stationed” games (e.g., Stormputt).
@immutable
class FormatConfig {
  /// Example: "stormputt", "stormputt18", or "custom:{uuid}".
  final String id;

  /// Human-friendly name shown in UI.
  final String name;

  /// Bump if semantics/shape change materially (not for everyday edits).
  final int version;

  /// Ordered list of stations (order matters).
  final List<StationDef> stations;

  /// Unit for custom distances only ('meter' or 'feet'). Standard distances
  /// follow each viewer's own unit setting instead.
  final String distanceUnit;

  /// Mode as stored. Null for formats saved before the mode existed; use
  /// [distanceMode], which infers it from the stations.
  final StationDistanceMode? storedDistanceMode;

  /// When the round ends: after every station, or on reaching
  /// [targetScore] (cycling the stations, at most [maxLaps] times).
  final RoundEnd roundEnd;
  final int targetScore;

  /// Target score: the target has to be hit exactly. Close to it, a
  /// station's putts drop to what can still reach it, and a station that
  /// would go past it scores 0.
  final bool targetExact;
  final int maxLaps;

  /// HORSE: the word spelled one letter per miss; its length is the lives.
  final String horseWord;

  /// Survival: lives each player starts with; every miss costs one.
  final int survivalLives;

  /// Survival: one station, played again and again from a starting
  /// distance that steps up each time (see [stationAtSequence]).
  final bool survivalIncreasing;

  /// Survival: lives as the letters of [horseWord], or [survivalLives].
  final SurvivalLivesStyle survivalLivesStyle;

  /// Survival: how players putt at a station.
  final SurvivalPutting survivalPutting;

  /// Gauntlet: where the round ends.
  final GauntletRoute gauntletRoute;

  /// Gauntlet: what an attempt that doesn't clear the station does.
  final GauntletMiss gauntletAfterMiss;

  /// Gauntlet: attempts a player gets; not through by then and their
  /// round is over, ranked by how far they got.
  final int gauntletMaxAttempts;

  /// Gauntlet: the stations are a ladder of distances, set by the first
  /// and last distance rather than one by one (see [ladderStations]).
  final bool gauntletLadder;

  /// Gauntlet: makes in an attempt that clear a station; 0 means all of
  /// its putts. A station with fewer putts needs all of them.
  final int gauntletMakesToAdvance;

  /// Score: where players putt from next, in order or by makes.
  final StationOrder stationOrder;

  /// Score by makes: attempts each player plays.
  final int byMakesAttempts;

  /// Makes that clear station [st] in a Gauntlet.
  int gauntletMakesNeeded(StationDef st) =>
      gauntletMakesToAdvance <= 0 || gauntletMakesToAdvance > st.putts
      ? st.putts
      : gauntletMakesToAdvance;

  static const int minSurvivalLives = 1;
  static const int maxSurvivalLives = 10;
  static const int defaultSurvivalLives = 2;

  /// Time: how the clock runs, and the seconds added per missed putt.
  /// [timeMode] also sets the clock for Score with [scoreTiesOnTime].
  final TimeMode timeMode;
  final int missPenaltySeconds;

  /// Score: rounds are timed too, and an equal score goes to the lower
  /// time. No miss penalty: a miss already costs its points.
  final bool scoreTiesOnTime;

  /// Score in order: seconds on one clock for the whole round; 0 is off.
  /// The stations repeat from S1 until the time runs out, and the station
  /// putted when it ran out is the last one that counts. Most points wins.
  final int timeLimitSeconds;

  /// Score in order and Time, in a player's own game: times all the
  /// stations are played through. See [playedRounds] and [unrolled].
  final int rounds;

  static const int maxRounds = 99;

  /// [rounds] where they count: a time limit repeats the stations by itself,
  /// and by makes has its attempts.
  int get playedRounds => hasRounds ? rounds.clamp(1, maxRounds) : 1;

  /// Whether this way to play can have more than one of [rounds].
  bool get hasRounds =>
      isTimeRound ||
      (roundEnd == RoundEnd.allStations && !isByMakes && !isTimeLimit);

  /// The same game with every station of every round written out. That is how
  /// it is played and scored, so it also shares its statistics with a game
  /// where the player added all those stations by hand.
  FormatConfig get unrolled => playedRounds == 1
      ? this
      : copyWith(
          rounds: 1,
          stations: [
            for (int i = 0; i < stations.length * playedRounds; i++)
              stations[i % stations.length].copyWith(key: 'S${i + 1}'),
          ],
        );

  /// Time limits to choose from, in seconds.
  static const List<int> timeLimitChoices = [
    30,
    60,
    90,
    120,
    180,
    240,
    300,
    420,
    600,
    900,
  ];
  static const int defaultTimeLimitSeconds = 120;

  /// [timeLimitSeconds] read from saved data: off, or one of the choices
  /// (the nearest one above).
  static int cleanTimeLimitSeconds(Object? raw) {
    final int v = (raw as num?)?.toInt() ?? 0;
    if (v <= 0) return 0;
    for (final int c in timeLimitChoices) {
      if (v <= c) return c;
    }
    return timeLimitChoices.last;
  }

  /// '2 min', '90 s', '1 min 30 s' for a time limit of [seconds].
  static String timeLimitLabel(int seconds) {
    final int min = seconds ~/ 60;
    final int sec = seconds % 60;
    if (min == 0) return '$sec s';
    return sec == 0 ? '$min min' : '$min min $sec s';
  }

  static const List<int> missPenaltyChoices = [0, 1, 2, 3, 5, 10, 15, 20, 30];

  static const String defaultHorseWord = 'HORSE';
  static const int maxHorseLetters = 10;

  /// Uppercase letters only, at most [maxHorseLetters]; HORSE when empty.
  static String cleanHorseWord(Object? raw) {
    final String letters = '${raw ?? ''}'.toUpperCase().replaceAll(
      RegExp(r'[^A-Z]'),
      '',
    );
    if (letters.isEmpty) return defaultHorseWord;
    return letters.length > maxHorseLetters
        ? letters.substring(0, maxHorseLetters)
        : letters;
  }

  static const int minTargetScore = 1;
  static const int maxTargetScore = 999;

  /// Lap limits to choose from; [unlimitedLaps] means no limit.
  static const List<int> maxLapChoices = [
    1,
    2,
    3,
    4,
    5,
    6,
    7,
    8,
    9,
    10,
    20,
    unlimitedLaps,
  ];

  static const int defaultMaxLaps = 3;

  /// Saved as [maxLaps] for no lap limit.
  static const int unlimitedLaps = 0;

  /// Laps a round without a limit is still capped at, so every lap loop
  /// stays finite. Far more than a round realistically plays.
  static const int unlimitedLapCap = 100;

  /// [maxLaps] read from saved data: no limit, one of the choices, or the
  /// nearest sensible value.
  static int cleanMaxLaps(Object? raw) {
    final int v = (raw as num?)?.toInt() ?? defaultMaxLaps;
    if (v <= unlimitedLaps) return unlimitedLaps;
    if (maxLapChoices.contains(v)) return v;
    return v > 10 ? 20 : v;
  }

  bool get hasLapLimit => maxLaps != unlimitedLaps;

  /// Laps the round can run to: [maxLaps], or [unlimitedLapCap].
  int get lapLimit => hasLapLimit ? maxLaps : unlimitedLapCap;

  /// The organizer's choice to save each player's round to their personal
  /// statistics. Only takes effect with [canSaveToStats]: see
  /// [savesToStats].
  final bool saveToStats;

  /// Distances in the standard list (`SettingsProvider.meterDstFull`), and
  /// in every `hitsPerDst` list of the statistics.
  static const int standardDistanceCount = 12;

  /// Personal statistics count putts per standard distance, so every
  /// station needs one.
  bool get canSaveToStats =>
      stations.isNotEmpty &&
      distanceMode == StationDistanceMode.standard &&
      stations.every((s) {
        final int di = s.distanceIndex ?? -1;
        return di >= 0 && di < standardDistanceCount;
      });

  /// Rounds are saved to the players' personal statistics.
  bool get savesToStats => saveToStats && canSaveToStats;

  /// Ranking weight per station saved in a target round; far above any
  /// points total, so fewer stations always ranks first.
  static const int _rankPerStation = 1000000;

  const FormatConfig({
    required this.id,
    required this.name,
    required this.version,
    required this.stations,
    this.distanceUnit = 'feet',
    StationDistanceMode? distanceMode,
    this.roundEnd = RoundEnd.allStations,
    this.targetScore = 50,
    this.targetExact = false,
    this.maxLaps = defaultMaxLaps,
    this.horseWord = defaultHorseWord,
    this.survivalLives = defaultSurvivalLives,
    this.survivalIncreasing = false,
    this.survivalLivesStyle = SurvivalLivesStyle.count,
    this.survivalPutting = SurvivalPutting.makeAll,
    this.gauntletRoute = GauntletRoute.oneWay,
    this.gauntletAfterMiss = GauntletMiss.backOne,
    this.gauntletMaxAttempts = defaultGauntletMaxAttempts,
    this.gauntletLadder = false,
    this.gauntletMakesToAdvance = 0,
    this.stationOrder = StationOrder.inOrder,
    this.byMakesAttempts = defaultByMakesAttempts,
    this.timeMode = TimeMode.perStation,
    this.missPenaltySeconds = 5,
    this.scoreTiesOnTime = false,
    this.timeLimitSeconds = 0,
    this.rounds = 1,
    this.saveToStats = false,
  }) : storedDistanceMode = distanceMode;

  /// The Time win condition: lowest time wins.
  bool get isTimeRound => roundEnd == RoundEnd.time && stations.isNotEmpty;

  /// Score with a time limit: stations repeat until the clock runs out,
  /// most points wins (see [timeLimitSeconds]).
  bool get isTimeLimit =>
      roundEnd == RoundEnd.allStations &&
      stationOrder == StationOrder.inOrder &&
      stations.isNotEmpty &&
      timeLimitSeconds > 0;

  int get timeLimitMs => timeLimitSeconds * 1000;

  /// Score with equal scores settled on time. Not with a time limit, where
  /// everyone gets the same time.
  bool get isScoreTiesOnTime =>
      roundEnd == RoundEnd.allStations &&
      stationOrder == StationOrder.inOrder &&
      stations.isNotEmpty &&
      scoreTiesOnTime &&
      !isTimeLimit;

  /// Rounds play against the clock: Time, Score settled on time, or Score
  /// with a time limit. All use the same Start, clock and (continuous)
  /// per-player flow.
  bool get isTimed => isTimeRound || isScoreTiesOnTime || isTimeLimit;

  /// A timed round with one clock for the whole round. A time limit always
  /// runs one clock.
  bool get isContinuousTime =>
      isTimeLimit || (isTimed && timeMode == TimeMode.continuous);

  /// Time limit: station sequences that count, once the clock has run out
  /// ([clockMs] at or past the limit); null while there is time left.
  /// [timePerSequence] is each station's share of the round's clock, as a
  /// continuous clock records it. A station counts when it was started
  /// before the time ran out, so the one putted at the buzzer counts and
  /// nothing after it does.
  int? timeLimitEndAt(List<int>? timePerSequence, int clockMs) {
    if (!isTimeLimit || clockMs < timeLimitMs) return null;
    final List<int> times = timePerSequence ?? const <int>[];
    int start = 0;
    int last = 0;
    for (int i = 0; i <= times.length; i++) {
      if (start >= timeLimitMs) break;
      last = i;
      if (i < times.length) start += times[i] < 0 ? 0 : times[i];
    }
    final int end = last + 1;
    return end > maxSequences ? maxSequences : end;
  }

  /// Seconds added per missed putt: Time only.
  int get effectiveMissPenaltySeconds => isTimeRound ? missPenaltySeconds : 0;

  /// Time round result: [timeMs] plus the penalty for [misses].
  int adjustedTimeMs(int timeMs, int misses) =>
      timeMs + misses * effectiveMissPenaltySeconds * 1000;

  /// Score settled on time, sort key, higher is better: points first, then
  /// the lower time. Keys add up over rounds (points, then total time); a
  /// round with no finished time counts as [_untimedMs], below any real
  /// time. One point is worth more than any sum of times can reach.
  static const int _untimedMs = 100000000; // about 28 hours
  static const int _scoreTimeScale = 100000000000;
  int scoreTimeRankValue({
    required int points,
    required bool timeFinal,
    required int timeMs,
  }) {
    final int time = (timeFinal && timeMs > 0)
        ? timeMs.clamp(0, _untimedMs - 1)
        : _untimedMs;
    return points * _scoreTimeScale - time;
  }

  /// Time sort key, higher is better: a finished round beats an unfinished
  /// one, then the lower adjusted time. Unfinished rounds rank by points.
  static const int _timeRankBase = 10000000000000;
  int timeRankValue({
    required bool finished,
    required int timeMs,
    required int misses,
    required int points,
  }) => finished ? _timeRankBase - adjustedTimeMs(timeMs, misses) : points;

  bool get isTargetRound =>
      roundEnd == RoundEnd.targetScore && stations.isNotEmpty;

  /// Target score hit exactly (see [targetExact]).
  bool get isExactTarget => isTargetRound && targetExact;

  /// Exact target: putts at station [index] with [left] points to go,
  /// where each point counts [factor] times (a one-player doubles team
  /// counts double). The fewest putts whose best result reaches [left];
  /// the station's own putts at most. 3 left at 1 point a hit is 3 putts.
  int exactPuttsAt(int index, int left, {int factor = 1}) {
    if (index < 0 || index >= stations.length) return 0;
    final StationDef st = stations[index];
    for (int n = 1; n < st.putts; n++) {
      final int best = st.points.stationPoints(
        hits: n,
        putts: n,
        weight: st.weight,
        madeMask: (1 << n) - 1,
      );
      if (best * factor >= left) return n;
    }
    return st.putts;
  }

  /// Whether one player can land on [targetScore] exactly within the lap
  /// limit, by the rules of [exactWalk].
  bool get canHitExactTarget {
    // Per station and number of putts: the points it can give.
    final Map<(int, int), Set<int>> results = {};
    Set<int> resultsAt(int station, int putts) =>
        results[(station, putts)] ??= _possiblePoints(stations[station], putts);

    final Set<int> totals = {0};
    for (int lap = 0; lap < lapLimit; lap++) {
      final int before = totals.length;
      for (int i = 0; i < stations.length; i++) {
        for (final int total in totals.toList()) {
          final int left = targetScore - total;
          for (final int points in resultsAt(i, exactPuttsAt(i, left))) {
            if (points == left) return true;
            if (points < left) totals.add(total + points);
          }
        }
      }
      // Another lap can't add anything either.
      if (totals.length == before) return false;
    }
    return false;
  }

  /// Every score [putts] putts at [st] can give.
  static Set<int> _possiblePoints(StationDef st, int putts) => {
    for (int hits = 0; hits <= putts; hits++)
      for (final int first in const [0, 1])
        for (final int last in putts == 1 ? [first] : const [0, 1])
          if (putts == 1
              ? hits == first
              : hits >= first + last && hits - first - last <= putts - 2)
            st.points.stationPoints(
              hits: hits,
              putts: putts,
              weight: st.weight,
              madeMask: putts == 1
                  ? first
                  : first |
                        last << (putts - 1) |
                        ((1 << (hits - first - last)) - 1) << 1,
            ),
  };

  /// Exact target: walks station sequences for a team (one member in
  /// singles) whose points count [factor] times. Before each station the
  /// putts drop to [exactPuttsAt] for the team's points left; a station
  /// whose team points go past the target scores 0 for every member. A
  /// station counts once every member has its putts in ([assumePlayed]:
  /// once its hits are there, for hits-only totals). Stops on the target.
  ///
  /// `points` is the team's (factored), `memberPoints` each member's own
  /// counted points, `entered` the stations every member played,
  /// `memberEntered` each member's, `nextPutts` the putts for the station
  /// after `entered`.
  ({
    int points,
    List<int> memberPoints,
    int entered,
    List<int> memberEntered,
    int? reachedAt,
    int nextPutts,
  })
  exactWalk(
    List<({List<int> hits, List<int> putts, List<int>? masks})> members, {
    int factor = 1,
    int? limit,
    bool assumePlayed = false,
  }) {
    final int max = limit == null || limit > maxSequences
        ? maxSequences
        : limit;
    int total = 0;
    int entered = 0;
    int? reachedAt;
    final List<int> own = List<int>.filled(members.length, 0);
    final List<int> ownEntered = List<int>.filled(members.length, 0);
    int nextPutts = 0;
    for (int s = 0; s < max && members.isNotEmpty; s++) {
      final int station = stationIndexForSequence(s);
      final int left = targetScore - total;
      final int cap = exactPuttsAt(station, left, factor: factor);
      nextPutts = cap;
      bool all = true;
      final List<int> pts = List<int>.filled(members.length, 0);
      for (int i = 0; i < members.length; i++) {
        final m = members[i];
        final bool played = assumePlayed
            ? s < m.hits.length
            : (s < m.putts.length && m.putts[s] > 0 && m.putts[s] >= cap);
        if (!played) {
          all = false;
          continue;
        }
        ownEntered[i] = s + 1;
        final List<int>? masks = m.masks;
        final StationDef st = stations[station];
        pts[i] = st.points.stationPoints(
          hits: s < m.hits.length ? m.hits[s] : 0,
          putts: cap,
          weight: st.weight,
          madeMask: (masks != null && s < masks.length) ? masks[s] : null,
        );
      }
      if (!all) break;
      final int sum = pts.fold<int>(0, (a, b) => a + b) * factor;
      entered = s + 1;
      nextPutts = 0;
      if (sum <= left) {
        total += sum;
        for (int i = 0; i < members.length; i++) {
          own[i] += pts[i];
        }
      }
      if (total == targetScore) {
        reachedAt = s + 1;
        break;
      }
    }
    if (reachedAt == null && entered < max && nextPutts == 0) {
      nextPutts = exactPuttsAt(
        stationIndexForSequence(entered),
        targetScore - total,
        factor: factor,
      );
    }
    return (
      points: total,
      memberPoints: own,
      entered: entered,
      memberEntered: ownEntered,
      reachedAt: reachedAt,
      nextPutts: nextPutts,
    );
  }

  /// Survival, any variant: misses cost lives and the last player left
  /// wins. (Named for HORSE, the word-and-fixed-putts variant.)
  bool get isHorse => roundEnd == RoundEnd.survival && stations.isNotEmpty;

  /// Survival with a word: every miss is a letter.
  bool get usesWord => survivalLivesStyle == SurvivalLivesStyle.word;

  /// One point per hit, whatever the stations' points settings: HORSE and
  /// Survival count hits, and Time ranks on the clock, so the score there
  /// is just the putts made.
  bool get onePointPerHit => isHorse || isTimeRound || isGauntlet;

  /// Gauntlet: clear the stations in order, each player on their own;
  /// fewest putts wins.
  bool get isGauntlet => roundEnd == RoundEnd.gauntlet && stations.isNotEmpty;

  /// Score by makes: each player's makes pick their next station, over a
  /// set number of attempts (see [StationOrder.byMakes]).
  bool get isByMakes =>
      roundEnd == RoundEnd.allStations &&
      stationOrder == StationOrder.byMakes &&
      stations.isNotEmpty;

  /// Each player putts from their own station on an attempt page: Gauntlet
  /// and Score by makes.
  bool get perPlayerStation => isGauntlet || isByMakes;

  /// Attempts Score by makes can play, to choose from.
  static const List<int> byMakesAttemptChoices = [
    5,
    10,
    15,
    20,
    25,
    30,
    40,
    50,
  ];
  static const int defaultByMakesAttempts = 20;

  /// [byMakesAttempts] read from saved data: one of the choices, or the
  /// nearest one above.
  static int cleanByMakesAttempts(Object? raw) {
    final int v = (raw as num?)?.toInt() ?? defaultByMakesAttempts;
    for (final int c in byMakesAttemptChoices) {
      if (v <= c) return c;
    }
    return byMakesAttemptChoices.last;
  }

  /// Score by makes: station (0-based) played on attempt [sequence]
  /// (0-based) by a player with per-attempt [hits]. The first attempt is
  /// on the last station; after that, the makes in the attempt before:
  /// S1 for none, one station up per make, the last station at most.
  int byMakesStationAt(List<int> hits, int sequence) {
    final int top = stations.length - 1;
    if (top < 0) return 0;
    if (sequence <= 0 || sequence - 1 >= hits.length) return top;
    final int before = byMakesStationAt(hits, sequence - 1);
    final int made = hits[sequence - 1].clamp(0, stations[before].putts);
    return made < top ? made : top;
  }

  /// Score by makes: stations played on each of the first [count]
  /// attempts, worked out in one pass.
  List<int> byMakesStations(List<int> hits, int count) {
    final int top = stations.length - 1;
    final List<int> out = <int>[];
    if (top < 0) return out;
    int at = top;
    for (int s = 0; s < count; s++) {
      out.add(at);
      final int h = s < hits.length ? hits[s] : 0;
      final int made = h.clamp(0, stations[at].putts);
      at = made < top ? made : top;
    }
    return out;
  }

  /// Station (0-based) a player putts from on page [sequence]: their own
  /// in a Gauntlet or Score by makes, otherwise the page's.
  int ownStationAt(List<int> hits, List<int> putts, int sequence) {
    if (isByMakes) return byMakesStationAt(hits, sequence);
    if (isGauntlet) return gauntletStationAt(hits, putts, sequence);
    return stationIndexForSequence(sequence);
  }

  /// Gauntlet there and back: up to the last station and back to S1.
  bool get gauntletThereAndBack =>
      isGauntlet &&
      gauntletRoute == GauntletRoute.thereAndBack &&
      stations.length > 1;

  /// Most attempts a Gauntlet allows, to choose from. 50 attempts of 2
  /// putts is the Runsjø game's 100-putt limit.
  static const List<int> gauntletAttemptChoices = [
    10,
    15,
    20,
    25,
    30,
    40,
    50,
    75,
    100,
  ];
  static const int defaultGauntletMaxAttempts = 50;

  /// [gauntletMaxAttempts] read from saved data: one of the choices, or
  /// the nearest one above.
  static int cleanGauntletMaxAttempts(Object? raw) {
    final int v = (raw as num?)?.toInt() ?? defaultGauntletMaxAttempts;
    for (final int c in gauntletAttemptChoices) {
      if (v <= c) return c;
    }
    return gauntletAttemptChoices.last;
  }

  /// Ladder stations for a Gauntlet: one per distance from [first] to
  /// [last], each [putts] putts. Standard distances step one index; custom
  /// ones 1 m or 3 ft ([unit]), ending exactly on [last]. At most 36.
  static List<StationDef> ladderStations({
    required StationDistanceMode mode,
    required String unit,
    required num first,
    required num last,
    required int putts,
  }) {
    final List<num> rungs = <num>[];
    final num step = mode == StationDistanceMode.custom
        ? (unit == 'meter' ? 1 : 3)
        : 1;
    final int dir = last >= first ? 1 : -1;
    for (num d = first; dir > 0 ? d <= last : d >= last; d += step * dir) {
      rungs.add(d);
      if (rungs.length >= 36) break;
    }
    if (rungs.isEmpty || (rungs.last != last && rungs.length < 36)) {
      rungs.add(last);
    }
    return [
      for (int i = 0; i < rungs.length; i++)
        mode == StationDistanceMode.custom
            ? StationDef(
                key: 'S${i + 1}',
                putts: putts,
                distanceIndex: null,
                customDistance: rungs[i] % 1 == 0
                    ? rungs[i].toStringAsFixed(0)
                    : '${rungs[i]}',
              )
            : StationDef(
                key: 'S${i + 1}',
                putts: putts,
                distanceIndex: rungs[i].toInt(),
              ),
    ];
  }

  /// Where a player stands in a Gauntlet after per-attempt [hits] and
  /// [putts], looking at the first [limit] attempts (all by default). An
  /// attempt counts once its putts reach that station's putts; stations
  /// can have different putts.
  GauntletState gauntletState(List<int> hits, List<int> putts, {int? limit}) {
    final int top = stations.length - 1;
    final bool back = gauntletThereAndBack;
    final int cap = limit == null || limit > maxSequences
        ? maxSequences
        : limit;
    int station = 0;
    bool up = true;
    int attempts = 0;
    int taken = 0;
    int made = 0;
    int? done;
    for (int s = 0; s < cap && top >= 0; s++) {
      final int need = stations[station].putts;
      final int p = s < putts.length ? putts[s] : 0;
      if (p < need) break;
      final int h = (s < hits.length ? hits[s] : 0).clamp(0, need);
      attempts = s + 1;
      taken += need;
      made += h;
      if (h >= gauntletMakesNeeded(stations[station])) {
        // Enough made (all, or the makes to advance): cleared, on to the
        // next station. One way finishes on
        // the last; there and back turns there and finishes on S1.
        if (up) {
          if (station < top) {
            station++;
          } else if (back) {
            up = false;
            station = top - 1;
          } else {
            done = s + 1;
            break;
          }
        } else if (station > 0) {
          station--;
        } else {
          done = s + 1;
          break;
        }
      } else {
        final bool none = h == 0;
        final GauntletMiss rule = gauntletAfterMiss;
        if (none && rule == GauntletMiss.backToStart) {
          // Missed them all: the whole route again from S1.
          station = 0;
          up = true;
        } else if ((none && rule == GauntletMiss.backOne) ||
            (h == 1 && rule == GauntletMiss.backToStart)) {
          // A step back, never before S1 or past the last.
          if (up) {
            if (station > 0) station--;
          } else if (station < top) {
            station++;
          }
        }
      }
    }
    return (
      station: station,
      goingUp: up,
      attempts: attempts,
      putts: taken,
      made: made,
      finishedAt: done,
      outOfAttempts: done == null && attempts >= gauntletMaxAttempts,
    );
  }

  /// Gauntlet: station played at attempt [sequence] (0-based) by a player
  /// with per-attempt [hits] and [putts]: where the attempts before it
  /// left them.
  int gauntletStationAt(List<int> hits, List<int> putts, int sequence) =>
      gauntletState(hits, putts, limit: sequence).station;

  /// Stations cleared along the route: up to the last, then (there and
  /// back) down again. Finishing counts as one more.
  int gauntletSteps(GauntletState st) {
    final int top = stations.length - 1;
    final int end = gauntletThereAndBack ? 2 * top : top;
    if (st.finishedAt != null) return end + 1;
    return st.goingUp ? st.station : 2 * top - st.station;
  }

  /// Gauntlet sort key, higher is better: finished beats unfinished, then
  /// fewer putts. Unfinished rounds rank by how far along the ladder they
  /// got, then fewer putts.
  int gauntletRankValue(GauntletState st) => st.finishedAt != null
      ? 1000000000 - st.putts
      : gauntletSteps(st) * 100000 + (99999 - st.putts);

  /// Survival where a player keeps putting until every putt is made:
  /// misses are entered, putts taken = makes + misses.
  bool get isSurvival => isHorse && survivalPutting == SurvivalPutting.makeAll;

  /// Survival where missed putts are lost for the next station: a player
  /// putts with the lives they have left. One station.
  bool get isLosePutts =>
      isHorse && survivalPutting == SurvivalPutting.losePutts;

  /// Survival on one station whose distance steps up each time.
  bool get isIncreasingSurvival => isHorse && survivalIncreasing;

  /// The value stored as roundEnd. Survival with a word and fixed putts is
  /// stored as 'horse', so app versions from before the merge still play
  /// it as HORSE.
  String get roundEndWire =>
      roundEnd == RoundEnd.survival &&
          usesWord &&
          survivalPutting == SurvivalPutting.fixedPutts
      ? 'horse'
      : roundEnd.name;

  /// How far the distance steps up per station played in increasing
  /// Survival: one index (standard), 1 m or 3 ft (custom).
  num get survivalDistanceStep => distanceMode == StationDistanceMode.custom
      ? (distanceUnit == 'meter' ? 1 : 3)
      : 1;

  /// Station played at sequence [index], with its distance for that
  /// sequence. In increasing Survival the one station's distance steps up
  /// by [survivalDistanceStep] every time it is played again.
  StationDef stationAtSequence(int index) {
    final StationDef base = stations[stationIndexForSequence(index)];
    if (!isIncreasingSurvival || index <= 0) return base;
    switch (distanceMode) {
      case StationDistanceMode.none:
        return base;
      case StationDistanceMode.standard:
        final int di = base.distanceIndex ?? -1;
        return di < 0 ? base : base.copyWith(distanceIndex: di + index);
      case StationDistanceMode.custom:
        final double? start = double.tryParse(
          (base.customDistance ?? '').trim().replaceAll(',', '.'),
        );
        if (start == null) return base;
        final double d = start + index * survivalDistanceStep;
        return base.copyWith(
          customDistance: d % 1 == 0 ? d.toStringAsFixed(0) : '$d',
        );
    }
  }

  /// Rounds whose stations repeat (S1..Sn, S1..Sn, ...) until decided.
  /// Gauntlet runs like one too: a page per attempt, past the last station.
  /// Score by makes too: a page per attempt, each player at their own
  /// station.
  bool get isCyclingRound =>
      isTargetRound || isHorse || isGauntlet || isByMakes || isTimeLimit;

  /// Lives: one per letter of the word, or [survivalLives].
  int get lives =>
      usesWord ? (horseWord.isEmpty ? 1 : horseWord.length) : survivalLives;

  /// Lose missed putts: putts a player (or team) has at a station after
  /// [misses] misses so far. Zero is out.
  int losePuttsAvailable(int misses) {
    final int left = lives - misses;
    return left < 0 ? 0 : left;
  }

  /// Survival: misses at station [st] from its stored [hits] and [putts]
  /// (putts taken = makes + misses).
  static int survivalMissesAt(StationDef st, int hits, int putts) {
    final int m = putts - hits.clamp(0, st.putts);
    return m < 0 ? 0 : m;
  }

  /// What [misses] look like: the letters ('HO') with a word, or the lives
  /// left ('1'). Empty for a word with no misses.
  String missesLabel(int misses) {
    if (usesWord) return lettersFor(misses);
    final int left = lives - misses;
    return '${left < 0 ? 0 : left}';
  }

  /// The letters a player has for [misses] misses, e.g. 'HO' for 2.
  String lettersFor(int misses) =>
      horseWord.substring(0, misses.clamp(0, horseWord.length));

  /// Station played at station sequence [index] (0-based page). In a
  /// cycling round the stations repeat: S1..Sn, S1..Sn, ...
  int stationIndexForSequence(int index) {
    if (stations.isEmpty) return 0;
    if (isCyclingRound) return index % stations.length;
    return index < stations.length ? index : stations.length - 1;
  }

  /// Most station sequences a round can have.
  int get maxSequences => isGauntlet
      ? gauntletMaxAttempts
      : isByMakes
      ? byMakesAttempts
      : isTimeLimit
      ? stations.length * unlimitedLapCap
      : isCyclingRound
      ? stations.length * lapLimit
      : stations.length;

  /// Which lap station sequence [index] is on (1-based).
  int lapForSequence(int index) =>
      stations.isEmpty ? 1 : index ~/ stations.length + 1;

  /// Progress in a target round from per-sequence [hits] and [putts].
  /// A sequence counts once its putts reach that station's putts.
  ///
  /// [endAt] is the round's last station: once anyone in the event
  /// reaches the target, the round ends there for everyone, so nothing
  /// past it counts and finishing it completes the round.
  TargetProgress targetProgress(
    List<int> hits,
    List<int> putts, {
    List<int>? madeMasks,
    int? endAt,
  }) {
    final int limit = endAt == null
        ? maxSequences
        : (endAt < maxSequences ? endAt : maxSequences);
    if (isGauntlet) {
      final GauntletState st = gauntletState(hits, putts, limit: limit);
      return TargetProgress(
        points: st.made,
        entered: st.attempts,
        reachedAt: st.finishedAt,
        maxSequences: limit,
      );
    }
    if (isByMakes) {
      // Every attempt scores at the player's own station; nobody reaches
      // a target, the round is over after the attempts.
      final List<int> at = byMakesStations(hits, limit);
      int points = 0;
      int entered = 0;
      for (int s = 0; s < limit; s++) {
        final int p = s < putts.length ? putts[s] : 0;
        if (p < stations[at[s]].putts) break;
        final int? mask = (madeMasks != null && s < madeMasks.length)
            ? madeMasks[s]
            : null;
        points += stationPointsAt(
          at[s],
          s < hits.length ? hits[s] : 0,
          madeMask: mask,
        );
        entered = s + 1;
      }
      return TargetProgress(
        points: points,
        entered: entered,
        reachedAt: null,
        maxSequences: limit,
      );
    }
    if (isTimeLimit) {
      // Stations in order, again and again; nobody reaches a target. The
      // round is over once the clock ran out ([endAt], see
      // [timeLimitEndAt]) and the station putted then is entered.
      int points = 0;
      int entered = 0;
      for (int s = 0; s < limit; s++) {
        final int station = stationIndexForSequence(s);
        final int p = s < putts.length ? putts[s] : 0;
        if (p < stations[station].putts) break;
        points += stationPointsAt(station, s < hits.length ? hits[s] : 0);
        entered = s + 1;
      }
      return TargetProgress(
        points: points,
        entered: entered,
        reachedAt: null,
        maxSequences: limit,
      );
    }
    if (isExactTarget) {
      final w = exactWalk([
        (hits: hits, putts: putts, masks: madeMasks),
      ], limit: limit);
      return TargetProgress(
        points: w.points,
        entered: w.entered,
        reachedAt: w.reachedAt,
        maxSequences: limit,
      );
    }
    int total = 0;
    int entered = 0;
    int? reachedAt;
    int misses = 0;
    int? eliminatedAt;
    for (int s = 0; s < limit; s++) {
      final StationDef st = stations[stationIndexForSequence(s)];
      final int p = s < putts.length ? putts[s] : 0;
      final int h = s < hits.length ? hits[s] : 0;
      if (isSurvival) {
        // Putt until the station's putts are all made; each miss costs a
        // life. Stored as hits = makes, putts = makes + misses.
        if (p <= 0) break;
        final int made = h.clamp(0, st.putts);
        total += made;
        misses += survivalMissesAt(st, h, p);
        if (misses >= lives) {
          entered = s + 1;
          eliminatedAt = s + 1;
          break;
        }
        if (made < st.putts) break; // not cleared yet
        entered = s + 1;
        continue;
      }
      if (isLosePutts) {
        // Putt with every putt left: stored as hits = makes, putts = the
        // putts the player had here. Each miss is a life and a putt gone.
        if (p <= 0) break;
        final int made = h.clamp(0, p);
        total += made;
        misses += p - made;
        entered = s + 1;
        if (misses >= lives) {
          eliminatedAt = s + 1;
          break;
        }
        continue;
      }
      if (p < st.putts) break;
      if (isHorse) {
        final int made = h.clamp(0, st.putts);
        total += made;
        misses += st.putts - made;
        entered = s + 1;
        if (misses >= lives) {
          eliminatedAt = s + 1;
          break;
        }
        continue;
      }
      final int? mask = (madeMasks != null && s < madeMasks.length)
          ? madeMasks[s]
          : null;
      total += stationPointsAt(stationIndexForSequence(s), h, madeMask: mask);
      entered = s + 1;
      if (total >= targetScore) {
        reachedAt = s + 1;
        break;
      }
    }
    return TargetProgress(
      points: total,
      entered: entered,
      reachedAt: reachedAt,
      maxSequences: limit,
      eliminatedAt: eliminatedAt,
      misses: misses,
    );
  }

  /// HORSE: the station the round ends on, from every player's progress
  /// (uncapped). After a station that everyone still in has played, the
  /// round ends once at most one player is left (none, playing alone).
  /// It also ends when the lap limit runs out. Null while undecided.
  int? horseRoundEnd(List<TargetProgress> players) {
    if (players.isEmpty) return null;
    final int leftToWin = players.length > 1 ? 1 : 0;
    for (int k = 1; k <= maxSequences; k++) {
      int alive = 0;
      for (final TargetProgress p in players) {
        final int? out = p.eliminatedAt;
        if (out != null && out <= k) continue;
        // Still in: must have played station k to know.
        if (p.entered < k) return null;
        alive++;
      }
      if (alive <= leftToWin || k == maxSequences) return k;
    }
    return null;
  }

  /// Survival sort key, every putting rule, higher is better: whoever
  /// stays in longest. Still in at the end beats being knocked out, a later
  /// knock-out beats an earlier one, then fewer misses, then more putts
  /// made. With the same lives for everyone, staying in longer is also
  /// making more putts, except with lose missed putts, where the putts
  /// shrink with the misses and staying in is what counts (as in Rienk).
  int horseRankValue(TargetProgress p) {
    final int survived = p.eliminatedAt ?? (p.maxSequences + 1);
    return survived * 100000000 + (9999 - p.misses) * 10000 + p.points;
  }

  /// HORSE in doubles: the team shares one word. Every member's misses add
  /// up, so one player can take all the letters. Station by station, the
  /// team is out on the first station where the shared misses reach the
  /// word's length, as soon as they do (a partner yet to putt there needn't).
  /// Otherwise a station counts once every member has played it. Each
  /// member is their per-station hits and putts. [endAt] caps the stations
  /// looked at (the round's end station). `entered` is the stations the
  /// whole team has played. A one-player team counts double, as in the
  /// results: each miss is two letters. Pass [soloCountsDouble] false for a
  /// player playing on their own (a singles match side).
  TargetProgress teamHorseProgress(
    List<({List<int> hits, List<int> putts})> members, {
    int? endAt,
    bool soloCountsDouble = true,
  }) {
    final int limit = endAt == null
        ? maxSequences
        : (endAt < maxSequences ? endAt : maxSequences);
    int points = 0;
    int misses = 0;
    int entered = 0;
    int? eliminatedAt;
    final int factor = soloCountsDouble && members.length == 1 ? 2 : 1;
    for (int s = 0; s < limit && members.isNotEmpty; s++) {
      final StationDef st = stations[stationIndexForSequence(s)];
      bool anyPlayed = false;
      bool allPlayed = true;
      for (final m in members) {
        final int p = s < m.putts.length ? m.putts[s] : 0;
        final int h = s < m.hits.length ? m.hits[s] : 0;
        if (isSurvival) {
          // A member who putted here counts their misses; they've played
          // it once all its putts are made.
          if (p <= 0) {
            allPlayed = false;
            continue;
          }
          final int made = h.clamp(0, st.putts);
          points += factor * made;
          misses += factor * survivalMissesAt(st, h, p);
          anyPlayed = true;
          if (made < st.putts) allPlayed = false;
          continue;
        }
        if (isLosePutts) {
          // Shared putt pool: each member putts with the putts the team had
          // at the start of the station; every miss shrinks it for both.
          if (p <= 0) {
            allPlayed = false;
            continue;
          }
          final int made = h.clamp(0, p);
          points += factor * made;
          misses += factor * (p - made);
          anyPlayed = true;
          continue;
        }
        if (p < st.putts) {
          allPlayed = false;
          continue;
        }
        final int made = h.clamp(0, st.putts);
        points += factor * made;
        misses += factor * (st.putts - made);
        anyPlayed = true;
      }
      if (!anyPlayed) break;
      if (misses >= lives) {
        eliminatedAt = s + 1;
        if (allPlayed) entered = s + 1;
        break;
      }
      if (!allPlayed) break;
      entered = s + 1;
    }
    return TargetProgress(
      points: points,
      entered: entered,
      reachedAt: null,
      maxSequences: limit,
      eliminatedAt: eliminatedAt,
      misses: misses,
    );
  }

  /// Station a doubles team reached the target on: the first station every
  /// member has played where their points added up reach it, or null. A
  /// one-player team counts double, as in the results. Each member is
  /// their per-station hits, putts and made-putt masks. [limit] caps the
  /// stations looked at (the round's end station).
  int? teamReachedAt(
    List<({List<int> hits, List<int> putts, List<int>? masks})> members, {
    int? limit,
  }) {
    if (members.isEmpty) return null;
    final int factor = members.length == 1 ? 2 : 1;
    if (isExactTarget) {
      return exactWalk(members, factor: factor, limit: limit).reachedAt;
    }
    final int max = limit == null
        ? maxSequences
        : (limit < maxSequences ? limit : maxSequences);
    int total = 0;
    for (int s = 0; s < max; s++) {
      final int station = stationIndexForSequence(s);
      final int need = stations[station].putts;
      for (final m in members) {
        if (s >= m.putts.length || m.putts[s] < need) return null;
        final List<int>? masks = m.masks;
        total +=
            factor *
            stationPointsAt(
              station,
              s < m.hits.length ? m.hits[s] : 0,
              madeMask: (masks != null && s < masks.length) ? masks[s] : null,
            );
      }
      if (total >= targetScore) return s + 1;
    }
    return null;
  }

  /// Sort key for a target round, higher is better: reaching the target in
  /// fewer stations beats more stations, ties go to the higher score, and
  /// anyone short of the target ranks below everyone who reached it.
  int targetRankValue(TargetProgress p) => p.reached
      ? (maxSequences + 1 - p.reachedAt!) * _rankPerStation + p.points
      : p.points;

  /// Points for station [index] given [hits] made, and which putts were
  /// made ([madeMask], bit 0 = first) when it was recorded.
  int stationPointsAt(int index, int hits, {int? madeMask}) {
    if (index < 0 || index >= stations.length) return 0;
    final StationDef s = stations[index];
    // HORSE, Survival and Time: one point per hit, whatever the station's
    // points settings.
    if (onePointPerHit) return hits.clamp(0, s.putts);
    if (isTimeLimit) {
      // The putts at the buzzer may be fewer than the station's, so the
      // first, last and every-putt bonuses don't apply.
      return s.points
          .copyWith(
            firstBonus: s.points.firstBonus.copyWith(enabled: false),
            lastBonus: s.points.lastBonus.copyWith(enabled: false),
            allBonus: s.points.allBonus.copyWith(enabled: false),
          )
          .stationPoints(hits: hits, putts: s.putts, weight: s.weight);
    }
    return s.points.stationPoints(
      hits: hits,
      putts: s.putts,
      weight: s.weight,
      madeMask: madeMask,
    );
  }

  /// Regulation points for a round: [hits] per station, plus the matching
  /// made-putt masks when recorded. Stations past the format's count (left
  /// over if stations were removed) score 1 point per hit, as before.
  int roundPoints(List<int> hits, {List<int>? madeMasks}) {
    if (isExactTarget) {
      // Putts drop near the target, overshooting scores 0, and nothing
      // counts after the target is hit.
      return exactWalk([
        (hits: hits, putts: const <int>[], masks: madeMasks),
      ], assumePlayed: true).points;
    }
    if (isCyclingRound) {
      // Stations repeat; nothing counts past the lap limit. By makes,
      // each attempt is at the station the one before picked.
      int total = 0;
      final int len = hits.length < maxSequences ? hits.length : maxSequences;
      final List<int>? own = isByMakes ? byMakesStations(hits, len) : null;
      for (int i = 0; i < len; i++) {
        final int? mask = (madeMasks != null && i < madeMasks.length)
            ? madeMasks[i]
            : null;
        total += stationPointsAt(
          own != null ? own[i] : stationIndexForSequence(i),
          hits[i],
          madeMask: mask,
        );
      }
      return total;
    }
    int total = 0;
    for (int i = 0; i < hits.length; i++) {
      if (i >= stations.length) {
        total += hits[i];
        continue;
      }
      final int? mask = (madeMasks != null && i < madeMasks.length)
          ? madeMasks[i]
          : null;
      total += stationPointsAt(i, hits[i], madeMask: mask);
    }
    return total;
  }

  /// Best possible regulation score: every putt made at every station.
  int get maxPoints {
    if (isByMakes) {
      // Every attempt on the last station, all made.
      final int top = stations.length - 1;
      final int putts = stations[top].putts;
      return byMakesAttempts *
          stationPointsAt(top, putts, madeMask: (1 << putts) - 1);
    }
    int total = 0;
    for (int i = 0; i < stations.length; i++) {
      final int putts = stations[i].putts;
      total += stationPointsAt(i, putts, madeMask: (1 << putts) - 1);
    }
    return total;
  }

  StationDistanceMode get distanceMode =>
      storedDistanceMode ?? StationDistanceMode.infer(stations);

  /// Display text for a station's distance, or null when it has none.
  ///
  /// [standardLabels] is the viewer's standard distance list in their unit
  /// setting (`SettingsProvider.dst`).
  String? stationDistanceText(StationDef s, List<String> standardLabels) {
    switch (distanceMode) {
      case StationDistanceMode.none:
        return null;
      case StationDistanceMode.standard:
        int di = s.distanceIndex ?? -1;
        // Increasing Survival can step past the list: stay at the longest.
        if (isIncreasingSurvival && di >= standardLabels.length) {
          di = standardLabels.length - 1;
        }
        if (di < 0 || di >= standardLabels.length) return null;
        return standardLabels[di];
      case StationDistanceMode.custom:
        final String raw = (s.customDistance ?? '').trim();
        if (raw.isEmpty) return null;
        final double? n = double.tryParse(raw);
        final String value = n == null
            ? raw
            : (n % 1 == 0 ? n.toStringAsFixed(0) : n.toString());
        return '$value $unitLabel';
    }
  }

  /// Copy whose stations only carry the distance field the mode uses, so
  /// stale values from another mode can't leak into scoring or stats.
  FormatConfig normalizedForDistanceMode() {
    final StationDistanceMode mode = distanceMode;
    return copyWith(
      distanceMode: mode,
      stations: [
        for (final s in stations)
          switch (mode) {
            StationDistanceMode.none => s.copyWith(
              distanceIndex: -1,
              maxDistanceIndex: null,
              choosesDistance: false,
              customDistance: null,
            ),
            StationDistanceMode.standard => s.copyWith(
              distanceIndex: s.distanceIndex ?? -1,
              customDistance: null,
            ),
            StationDistanceMode.custom => s.copyWith(
              distanceIndex: null,
              maxDistanceIndex: null,
              choosesDistance: false,
              customDistance: s.customDistance,
            ),
          },
      ],
    );
  }

  /// Total putts = sum of station putts.
  int get totalPutts => stations.fold(0, (sum, s) => sum + s.putts);

  /// Required putts per station (ordered).
  List<int> get requiredPuttsPerStation =>
      stations.map((s) => s.putts).toList(growable: false);

  /// Weight (points per make) per station (ordered).
  List<int> get stationWeights =>
      stations.map((s) => s.weight).toList(growable: false);

  /// True if any station uses a non-standard distance (customDistance).
  bool get hasCustomDistances => stations.any((s) => !s.isStandard);

  bool get usesMeters => distanceUnit.toLowerCase().startsWith('m');

  String get unitLabel => usesMeters ? 'm' : 'ft';

  /// Default auto-label (S1…Sn) helper.
  static String autoLabel(int indexZeroBased) => 'S${indexZeroBased + 1}';

  /// Preferred label at index using auto-label fallback if no distance/override.
  String stationDisplayLabelAt(int index, DistanceLabeler labeler) {
    final s = stations[index];
    if (s.labelOverride != null && s.labelOverride!.trim().isNotEmpty) {
      return s.labelOverride!;
    }
    if (s.distanceIndex != null && s.distanceIndex! >= 0) {
      return labeler(s.distanceIndex!);
    }
    return autoLabel(index);
  }

  factory FormatConfig.fromJson(Map<String, dynamic> json) {
    final String id = (json['id'] as String?)?.trim().isNotEmpty == true
        ? (json['id'] as String).trim()
        : 'custom';
    final String name = (json['name'] as String?)?.trim().isNotEmpty == true
        ? (json['name'] as String).trim()
        : 'Stations';
    final int version = (json['version'] as num?)?.toInt() ?? 1;

    final List<dynamic> raw = (json['stations'] is List)
        ? (json['stations'] as List)
        : const [];
    // Points rules briefly lived on the format; such formats apply them to
    // every station that has none of its own.
    final Object? formatPoints = json['points'];
    final List<StationDef> stations = raw
        .whereType<Map>()
        .map((m) {
          final Map<String, dynamic> sj = Map<String, dynamic>.from(m);
          if (formatPoints is Map && sj['points'] == null) {
            sj['points'] = formatPoints;
          }
          return StationDef.fromJson(sj);
        })
        .toList(growable: false);

    final String unitRaw =
        (json['distanceUnit'] as String?)?.trim().toLowerCase() ?? 'feet';
    final String normalizedUnit = unitRaw.startsWith('m') ? 'meter' : 'feet';

    return FormatConfig(
      id: id,
      name: name,
      version: version,
      stations: stations,
      distanceUnit: normalizedUnit,
      distanceMode: StationDistanceMode.tryParse(json['distanceMode']),
      roundEnd: RoundEnd.parse(json['roundEnd']),
      targetExact: json['targetExact'] == true,
      targetScore: ((json['targetScore'] as num?)?.toInt() ?? 50).clamp(
        minTargetScore,
        maxTargetScore,
      ),
      maxLaps: cleanMaxLaps(json['maxLaps']),
      horseWord: cleanHorseWord(json['horseWord']),
      survivalLives:
          ((json['survivalLives'] as num?)?.toInt() ?? defaultSurvivalLives)
              .clamp(minSurvivalLives, maxSurvivalLives),
      survivalIncreasing: json['survivalIncreasing'] == true,
      // Saved before the merge: 'horse' was a word with fixed putts,
      // 'survival' lives with every putt made.
      survivalLivesStyle:
          SurvivalLivesStyle.tryParse(json['survivalLivesStyle']) ??
          (json['roundEnd'] == 'horse'
              ? SurvivalLivesStyle.word
              : SurvivalLivesStyle.count),
      survivalPutting:
          SurvivalPutting.tryParse(json['survivalPutting']) ??
          (json['roundEnd'] == 'horse'
              ? SurvivalPutting.fixedPutts
              : SurvivalPutting.makeAll),
      gauntletRoute: GauntletRoute.parse(json['gauntletRoute']),
      gauntletAfterMiss: GauntletMiss.parse(
        json['gauntletAfterMiss'],
        legacyStepBack: json['gauntletStepBack'],
      ),
      gauntletMaxAttempts: cleanGauntletMaxAttempts(
        json['gauntletMaxAttempts'],
      ),
      gauntletLadder: json['gauntletLadder'] == true,
      gauntletMakesToAdvance:
          ((json['gauntletMakesToAdvance'] as num?)?.toInt() ?? 0).clamp(
            0,
            StationDef.maxPutts,
          ),
      stationOrder: StationOrder.parse(json['stationOrder']),
      byMakesAttempts: cleanByMakesAttempts(json['byMakesAttempts']),
      timeMode: TimeMode.parse(json['timeMode']),
      missPenaltySeconds: () {
        final int v = (json['missPenaltySeconds'] as num?)?.toInt() ?? 5;
        return v.clamp(0, missPenaltyChoices.last);
      }(),
      scoreTiesOnTime: json['scoreTiesOnTime'] == true,
      timeLimitSeconds: cleanTimeLimitSeconds(json['timeLimitSeconds']),
      rounds: ((json['rounds'] as num?)?.toInt() ?? 1).clamp(1, maxRounds),
      saveToStats: json['saveToStats'] == true,
    );
  }

  /// Empty config for bootstrapping editors (validate() will still enforce bounds).
  factory FormatConfig.empty({
    String name = 'Stations',
    String distanceUnit = 'feet',
  }) => FormatConfig(
    id: 'custom',
    name: name,
    version: 1,
    stations: const <StationDef>[],
    distanceUnit: distanceUnit,
  );

  /// Starting point for a brand-new format: one blank station, so the
  /// editor never shows a count the config does not actually have.
  factory FormatConfig.starter({
    String name = 'Stations',
    String distanceUnit = 'feet',
  }) => FormatConfig(
    id: 'custom',
    name: name,
    version: 1,
    stations: [StationDef.blank.copyWith(key: 'S1')],
    distanceUnit: distanceUnit,
    distanceMode: StationDistanceMode.standard,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'version': version,
    'stations': stations.map((s) => s.toJson()).toList(growable: false),
    'distanceUnit': distanceUnit,
    'distanceMode': distanceMode.wire,
    'roundEnd': roundEndWire,
    'targetScore': targetScore,
    'targetExact': targetExact,
    'maxLaps': maxLaps,
    'horseWord': horseWord,
    'survivalLives': survivalLives,
    'survivalIncreasing': survivalIncreasing,
    'survivalLivesStyle': survivalLivesStyle.name,
    'survivalPutting': survivalPutting.name,
    'gauntletRoute': gauntletRoute.name,
    'gauntletAfterMiss': gauntletAfterMiss.name,
    'gauntletMaxAttempts': gauntletMaxAttempts,
    'gauntletLadder': gauntletLadder,
    'gauntletMakesToAdvance': gauntletMakesToAdvance,
    'stationOrder': stationOrder.name,
    'byMakesAttempts': byMakesAttempts,
    'timeMode': timeMode.name,
    'missPenaltySeconds': missPenaltySeconds,
    'scoreTiesOnTime': scoreTiesOnTime,
    'timeLimitSeconds': timeLimitSeconds,
    'rounds': rounds,
    'saveToStats': saveToStats,
  };

  FormatConfig copyWith({
    String? id,
    String? name,
    int? version,
    List<StationDef>? stations,
    String? distanceUnit,
    StationDistanceMode? distanceMode,
    RoundEnd? roundEnd,
    int? targetScore,
    bool? targetExact,
    int? maxLaps,
    String? horseWord,
    int? survivalLives,
    bool? survivalIncreasing,
    SurvivalLivesStyle? survivalLivesStyle,
    SurvivalPutting? survivalPutting,
    GauntletRoute? gauntletRoute,
    GauntletMiss? gauntletAfterMiss,
    int? gauntletMaxAttempts,
    bool? gauntletLadder,
    int? gauntletMakesToAdvance,
    StationOrder? stationOrder,
    int? byMakesAttempts,
    TimeMode? timeMode,
    int? missPenaltySeconds,
    bool? scoreTiesOnTime,
    int? timeLimitSeconds,
    int? rounds,
    bool? saveToStats,
  }) {
    return FormatConfig(
      id: id ?? this.id,
      name: name ?? this.name,
      version: version ?? this.version,
      stations: stations ?? this.stations,
      distanceUnit: distanceUnit ?? this.distanceUnit,
      distanceMode: distanceMode ?? storedDistanceMode,
      roundEnd: roundEnd ?? this.roundEnd,
      targetScore: targetScore ?? this.targetScore,
      targetExact: targetExact ?? this.targetExact,
      maxLaps: maxLaps ?? this.maxLaps,
      horseWord: horseWord ?? this.horseWord,
      survivalLives: survivalLives ?? this.survivalLives,
      survivalIncreasing: survivalIncreasing ?? this.survivalIncreasing,
      survivalLivesStyle: survivalLivesStyle ?? this.survivalLivesStyle,
      survivalPutting: survivalPutting ?? this.survivalPutting,
      gauntletRoute: gauntletRoute ?? this.gauntletRoute,
      gauntletAfterMiss: gauntletAfterMiss ?? this.gauntletAfterMiss,
      gauntletMaxAttempts: gauntletMaxAttempts ?? this.gauntletMaxAttempts,
      gauntletLadder: gauntletLadder ?? this.gauntletLadder,
      gauntletMakesToAdvance:
          gauntletMakesToAdvance ?? this.gauntletMakesToAdvance,
      stationOrder: stationOrder ?? this.stationOrder,
      byMakesAttempts: byMakesAttempts ?? this.byMakesAttempts,
      timeMode: timeMode ?? this.timeMode,
      missPenaltySeconds: missPenaltySeconds ?? this.missPenaltySeconds,
      scoreTiesOnTime: scoreTiesOnTime ?? this.scoreTiesOnTime,
      timeLimitSeconds: timeLimitSeconds ?? this.timeLimitSeconds,
      rounds: rounds ?? this.rounds,
      saveToStats: saveToStats ?? this.saveToStats,
    );
  }

  /// Returns null if valid; otherwise an error message.
  String? validate() {
    if (name.trim().isEmpty) return 'Name is required.';
    if (stations.isEmpty) return 'At least one station is required.';
    if (isIncreasingSurvival) {
      if (stations.length != 1) {
        return 'Increasing distance uses exactly one station.';
      }
      final StationDef st = stations.first;
      final bool hasStart = switch (distanceMode) {
        StationDistanceMode.none => false,
        StationDistanceMode.standard => (st.distanceIndex ?? -1) >= 0,
        StationDistanceMode.custom =>
          double.tryParse(
                (st.customDistance ?? '').trim().replaceAll(',', '.'),
              ) !=
              null,
      };
      if (!hasStart) return 'Set the starting distance for S1.';
    }
    if (isGauntlet &&
        gauntletRoute == GauntletRoute.thereAndBack &&
        stations.length < 2) {
      return 'There and back needs at least two stations.';
    }
    if (isByMakes) {
      final int putts = stations.first.putts;
      if (stations.any((st) => st.putts != putts)) {
        return 'By makes: every station has the same putts.';
      }
      if (stations.length != putts + 1) {
        return 'By makes: one station per number of makes, so '
            '${putts + 1} stations for $putts putts.';
      }
    }
    if (isLosePutts) {
      if (stations.length != 1) {
        return 'Lose missed putts uses exactly one station.';
      }
      if (stations.first.putts != lives) {
        return 'Lose missed putts: S1 starts with one putt per life '
            '($lives).';
      }
    }

    // Bounds: 1–36 stations
    if (stations.isEmpty || stations.length > 36) {
      return 'Station count must be between 1 and 36.';
    }

    int sumPutts = 0;
    final keys = <String>{};
    for (var i = 0; i < stations.length; i++) {
      final s = stations[i];

      // Unique key
      if (!keys.add(s.key)) return 'Station keys must be unique.';

      // Putts: 1 to StationDef.maxPutts per station
      if (s.putts < 1 || s.putts > StationDef.maxPutts) {
        return 'Station ${i + 1}: putts must be between 1 and '
            '${StationDef.maxPutts}.';
      }

      // Distance semantics:
      //  - distanceIndex >= 0  => standard distance (ok)
      //  - distanceIndex == -1 => Not defined (ok)
      //  - distanceIndex == null && customDistance provided => custom (ok)
      //  - distanceIndex < -1  => invalid
      if (s.distanceIndex != null && s.distanceIndex! < -1) {
        return 'Station ${i + 1}: distance index invalid.';
      }
      final int? max = s.maxDistanceIndex;
      if (max != null &&
          (max < (s.distanceIndex ?? -1) || max >= standardDistanceCount)) {
        return 'Station ${i + 1}: the max distance is shorter than the min.';
      }
      // No requirement to fill distance when "Not defined" (-1) is used
      // or when customDistance is provided.

      // Weights must be >= 0
      if (s.weight < 0) return 'Station ${i + 1}: weight must be >= 0.';

      sumPutts += s.putts;
    }

    if (sumPutts <= 0) return 'Total putts must be > 0.';
    if (saveToStats && !canSaveToStats) {
      return 'Set a standard distance on every station, or turn off saving '
          'rounds to player statistics.';
    }
    return null;
  }
}

/// Built-in fallbacks used only if DB config is missing (legacy compatibility).
///
/// NOTE: distanceIndex values must match your SettingsProvider's distance table,
/// e.g., 0 => "5 m"/"16 ft", 1 => "6 m"/"20 ft", etc.
class BuiltInFormats {
  static const stormputt = FormatConfig(
    id: 'stormputt',
    name: 'Stormputt',
    version: 1,
    distanceUnit: 'feet',
    stations: [
      StationDef(key: 's1', distanceIndex: 0, putts: 6),
      StationDef(key: 's2', distanceIndex: 1, putts: 6),
      StationDef(key: 's3', distanceIndex: 2, putts: 6),
      StationDef(key: 's4', distanceIndex: 3, putts: 6),
      StationDef(key: 's5', distanceIndex: 4, putts: 6),
      StationDef(key: 's6', distanceIndex: 5, putts: 6),
    ],
  );

  static const stormputt18 = FormatConfig(
    id: 'stormputt18',
    name: 'Stormputt 18',
    version: 1,
    distanceUnit: 'feet',
    stations: [
      StationDef(key: 's1', distanceIndex: 0, putts: 3),
      StationDef(key: 's2', distanceIndex: 1, putts: 3),
      StationDef(key: 's3', distanceIndex: 2, putts: 3),
      StationDef(key: 's4', distanceIndex: 3, putts: 3),
      StationDef(key: 's5', distanceIndex: 4, putts: 3),
      StationDef(key: 's6', distanceIndex: 5, putts: 3),
    ],
  );

  static FormatConfig byId(String? id) {
    switch (id) {
      case 'stormputt18':
        return stormputt18;
      case 'stormputt':
      default:
        return stormputt;
    }
  }
}

/// Convenience helpers for reading format totals from dynamic JSON or models.
class FormatConfigUtils {
  /// Returns total putts by summing stations.putts.
  /// Accepts a `FormatConfig`, a JSON `Map` with `stations`, or `null`.
  static int totalPuttsOf(dynamic cfg) {
    if (cfg == null) return 0;
    if (cfg is FormatConfig) return cfg.totalPutts;
    if (cfg is Map<String, dynamic>) {
      final stations = cfg['stations'];
      if (stations is List) {
        int sum = 0;
        for (final s in stations) {
          if (s is Map) {
            final p = s['putts'];
            if (p is num) sum += p.toInt();
          }
        }
        return sum;
      }
    }
    return 0;
  }
}
