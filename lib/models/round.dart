/// Rating movement stamped onto a round when its field event was rated.
class RoundRatingSummary {
  const RoundRatingSummary({
    required this.oldRating,
    required this.newRating,
    required this.delta,
    required this.place,
    required this.fieldSize,
  });

  final int oldRating;
  final int newRating;
  final int delta;
  final int place;
  final int fieldSize;

  factory RoundRatingSummary.fromJson(Map<dynamic, dynamic> json) {
    final int oldRating = (json['old'] as num?)?.toInt() ?? 0;
    final int newRating = (json['new'] as num?)?.toInt() ?? 0;
    return RoundRatingSummary(
      oldRating: oldRating,
      newRating: newRating,
      delta: (json['delta'] as num?)?.toInt() ?? (newRating - oldRating),
      place: (json['place'] as num?)?.toInt() ?? 0,
      fieldSize: (json['fieldSize'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'old': oldRating,
    'new': newRating,
    'delta': delta,
    'place': place,
    'fieldSize': fieldSize,
  };
}

class Round {
  String? uid;
  String? dst;
  String? game;
  DateTime? date;
  int? score;
  int? opponentScore;
  int? putts;
  int? hits;
  int? misses;
  int? totalScore;
  double? percentHits;
  List? hitsPerDst;
  List? puttsPerDst;
  List? hitsPerSequence;
  List? puttsPerSequence;
  List? tieBreakHitsPerSequence;
  List? tieBreakPuttsPerSequence;

  /// Stations only: which putts were made at each station, as a bitmask
  /// (bit 0 = first putt). Only recorded when the format has a first- or
  /// last-putt bonus; hit counts stay in [hitsPerSequence].
  List<int>? madePerSequence;

  /// Time rounds: milliseconds spent at each station.
  List<int>? timePerSequence;

  /// Time rounds: when the running clock was started (epoch ms), or null
  /// while it is stopped.
  int? timerStartedAt;

  /// Time rounds: time banked while the clock is paused (per station: the
  /// current station's; continuous: the round's so far).
  int? timeBankedMs;

  /// Time rounds: the whole round's time, fixed (locked) when the round is
  /// saved. Editing scores afterwards doesn't change it.
  int? timeTotalMs;
  List<String>? tags;
  int? group;
  bool? finished;

  /// The round in an event is saved, but not yet in the player's statistics.
  bool statsPending;
  bool? dns;
  bool? dnf;
  bool? rated;

  /// Rating movement for this round, present once the event has been rated.
  /// Distinct from [rated], which means "this round counts" for JYLY.
  RoundRatingSummary? ratingSummary;
  String? ratingId;
  bool? win;
  bool? finishedEarly;

  /// True when the round was played and saved from the watch app.
  bool? fromWatch;

  // Aim-specific fields
  DateTime? startTime;
  List<int>? puttDurationsMs;
  List<double?>? hitOffsetsX;
  List<double?>? hitOffsetsY;
  double? accuracy;
  double? precision;

  Round({
    this.uid,
    this.date,
    this.game,
    this.dst,
    this.score,
    this.opponentScore,
    this.putts,
    this.hits,
    this.misses,
    this.totalScore,
    this.percentHits,
    this.hitsPerDst,
    this.puttsPerDst,
    this.hitsPerSequence,
    this.puttsPerSequence,
    this.tieBreakHitsPerSequence,
    this.tieBreakPuttsPerSequence,
    this.madePerSequence,
    this.timePerSequence,
    this.timerStartedAt,
    this.timeBankedMs,
    this.timeTotalMs,
    this.tags,
    this.group,
    this.finished,
    this.statsPending = false,
    this.dns,
    this.dnf,
    this.rated,
    this.ratingSummary,
    this.ratingId,
    this.win,
    this.finishedEarly,
    this.fromWatch,
    this.startTime,
    this.puttDurationsMs,
    this.hitOffsetsX,
    this.hitOffsetsY,
    this.accuracy,
    this.precision,
  });

  Round.fromJson(Map<String, dynamic> json)
    : uid = json['uid'],
      dst = json['dst'],
      game = json['game'],
      date = json['date'],
      score = json['score'],
      opponentScore = json['opponentScore'],
      putts = json['putts'],
      hits = json['hits'],
      misses = json['misses'],
      totalScore = json['totalScore'],
      percentHits = json['percentHits'],
      hitsPerDst = json['hitsPerDst'] != null
          ? List<int>.from(json['hitsPerDst'].map((e) => e as int))
          : null,
      puttsPerDst = json['puttsPerDst'] != null
          ? List<int>.from(json['puttsPerDst'].map((e) => e as int))
          : null,
      tags = json['tags'] != null ? List<String>.from(json['tags']) : null,
      group = json['group'],
      finished = json['finished'],
      statsPending = json['savingKey'] != null,
      dns = json['dns'],
      dnf = json['dnf'],
      rated = (json['rated'] as bool?) ?? true,
      ratingSummary = json['ratingSummary'] is Map
          ? RoundRatingSummary.fromJson(
              Map<dynamic, dynamic>.from(json['ratingSummary'] as Map),
            )
          : null,
      ratingId = json['ratingId'] as String?,
      win = json['win'],
      finishedEarly = json['finishedEarly'],
      hitsPerSequence = json['hitsPerSequence'] != null
          ? List<int>.from(json['hitsPerSequence'].map((e) => e as int))
          : null,
      puttsPerSequence = json['puttsPerSequence'] != null
          ? List<int>.from(json['puttsPerSequence'].map((e) => e as int))
          : null,
      tieBreakHitsPerSequence = json['tieBreakHitsPerSequence'] != null
          ? List<int>.from(json['tieBreakHitsPerSequence'].map((e) => e as int))
          : null,
      timePerSequence = json['timePerSequence'] is List
          ? List<int>.from(
              (json['timePerSequence'] as List).map(
                (e) => (e as num?)?.toInt() ?? 0,
              ),
            )
          : null,
      timerStartedAt = (json['timerStartedAt'] as num?)?.toInt(),
      timeBankedMs = (json['timeBankedMs'] as num?)?.toInt(),
      timeTotalMs = (json['timeTotalMs'] as num?)?.toInt(),
      madePerSequence = json['madePerSequence'] is List
          ? List<int>.from(
              (json['madePerSequence'] as List).map(
                (e) => (e as num?)?.toInt() ?? 0,
              ),
            )
          : null,
      tieBreakPuttsPerSequence = json['tieBreakPuttsPerSequence'] != null
          ? List<int>.from(
              json['tieBreakPuttsPerSequence'].map((e) => e as int),
            )
          : null,
      startTime = json['startTime'] != null
          ? DateTime.tryParse(json['startTime'] as String)
          : null,
      puttDurationsMs = json['puttDurationsMs'] != null
          ? List<int>.from(
              (json['puttDurationsMs'] as List).map((e) => (e as num).toInt()),
            )
          : null,
      hitOffsetsX = json['hitOffsetsX'] != null
          ? List<double?>.from(
              json['hitOffsetsX'].map(
                (e) => e != null ? (e as num).toDouble() : null,
              ),
            )
          : null,
      hitOffsetsY = json['hitOffsetsY'] != null
          ? List<double?>.from(
              json['hitOffsetsY'].map(
                (e) => e != null ? (e as num).toDouble() : null,
              ),
            )
          : null,
      accuracy = (json['accuracy'] as num?)?.toDouble(),
      precision = (json['precision'] as num?)?.toDouble();

  Map<String, dynamic> toJson() {
    return {
      'uid': uid,
      'dst': dst,
      'game': game,
      'date': date?.toIso8601String(),
      'score': score,
      'opponentScore': opponentScore,
      'putts': putts,
      'hits': hits,
      'misses': misses,
      'totalScore': totalScore,
      'percentHits': percentHits,
      'hitsPerDst': hitsPerDst,
      'puttsPerDst': puttsPerDst,
      'hitsPerSequence': hitsPerSequence,
      'puttsPerSequence': puttsPerSequence,
      'tieBreakHitsPerSequence': tieBreakHitsPerSequence,
      'tieBreakPuttsPerSequence': tieBreakPuttsPerSequence,
      if (madePerSequence != null) 'madePerSequence': madePerSequence,
      if (timePerSequence != null) 'timePerSequence': timePerSequence,
      if (timerStartedAt != null) 'timerStartedAt': timerStartedAt,
      if (timeBankedMs != null) 'timeBankedMs': timeBankedMs,
      if (timeTotalMs != null) 'timeTotalMs': timeTotalMs,
      'tags': tags,
      'group': group,
      'finished': finished,
      'dns': dns,
      'dnf': dnf,
      'rated': rated,
      if (ratingSummary != null) 'ratingSummary': ratingSummary!.toJson(),
      if (ratingId != null) 'ratingId': ratingId,
      'win': win,
      'finishedEarly': finishedEarly,
      'startTime': startTime?.toIso8601String(),
      'puttDurationsMs': puttDurationsMs,
      'hitOffsetsX': hitOffsetsX,
      'hitOffsetsY': hitOffsetsY,
      'accuracy': accuracy,
      'precision': precision,
    };
  }
}
