/// Audited rating outcome for a single player in a field round.
class FieldRatingPlayerAudit {
  const FieldRatingPlayerAudit({
    required this.uid,
    required this.place,
    required this.score,
    required this.ratingOld,
    required this.ratingNew,
    required this.expected,
    required this.actual,
    required this.confidence,
    required this.rawDelta,
    required this.roundedDelta,
  });

  final String uid;
  final int place;
  final int score;
  final int ratingOld;
  final int ratingNew;
  final double expected;
  final double actual;
  final double confidence;
  final double rawDelta;
  final int roundedDelta;

  factory FieldRatingPlayerAudit.fromJson(
    String uid,
    Map<dynamic, dynamic> json,
  ) {
    return FieldRatingPlayerAudit(
      uid: uid,
      place: (json['place'] as num?)?.toInt() ?? 0,
      score: (json['score'] as num?)?.toInt() ?? 0,
      ratingOld: (json['ratingOld'] as num?)?.toInt() ?? 0,
      ratingNew: (json['ratingNew'] as num?)?.toInt() ?? 0,
      expected: (json['expected'] as num?)?.toDouble() ?? 0,
      actual: (json['actual'] as num?)?.toDouble() ?? 0,
      confidence: (json['confidence'] as num?)?.toDouble() ?? 0,
      rawDelta: (json['rawDelta'] as num?)?.toDouble() ?? 0,
      roundedDelta: (json['roundedDelta'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'uid': uid,
      'place': place,
      'score': score,
      'ratingOld': ratingOld,
      'ratingNew': ratingNew,
      'expected': expected,
      'actual': actual,
      'confidence': confidence,
      'rawDelta': rawDelta,
      'roundedDelta': roundedDelta,
    };
  }
}

/// Full audit of one rated field round, stored under
/// `_competeMatches/fieldRatingResults/{ratingId}`.
class FieldRatingAudit {
  const FieldRatingAudit({
    required this.ratingId,
    required this.eventId,
    required this.eventPath,
    required this.roundIndex,
    required this.format,
    required this.fieldSize,
    required this.resultsHash,
    required this.putts,
    required this.avgDistanceMeters,
    required this.puttFactor,
    required this.distanceFactor,
    required this.effectiveK,
    required this.players,
    required this.createdAt,
  });

  final String ratingId;
  final String eventId;
  final String eventPath;
  final int roundIndex;
  final String format;
  final int fieldSize;

  /// Hash of the entrant uids and scores; identifies a re-finish as a no-op.
  final String resultsHash;
  final int putts;
  final double avgDistanceMeters;
  final double puttFactor;
  final double distanceFactor;
  final double effectiveK;

  /// Keyed by uid.
  final Map<String, FieldRatingPlayerAudit> players;
  final DateTime createdAt;

  factory FieldRatingAudit.fromJson(Map<dynamic, dynamic> json) {
    final Map<String, FieldRatingPlayerAudit> players =
        <String, FieldRatingPlayerAudit>{};
    final dynamic rawPlayers = json['players'];
    if (rawPlayers is Map) {
      for (final MapEntry<dynamic, dynamic> entry in rawPlayers.entries) {
        if (entry.value is! Map) continue;
        final String uid = entry.key.toString();
        players[uid] = FieldRatingPlayerAudit.fromJson(
          uid,
          Map<dynamic, dynamic>.from(entry.value as Map),
        );
      }
    }

    return FieldRatingAudit(
      ratingId: (json['ratingId'] ?? '').toString(),
      eventId: (json['eventId'] ?? '').toString(),
      eventPath: (json['eventPath'] ?? '').toString(),
      roundIndex: (json['roundIndex'] as num?)?.toInt() ?? 0,
      format: (json['format'] ?? '').toString(),
      fieldSize: (json['fieldSize'] as num?)?.toInt() ?? 0,
      resultsHash: (json['resultsHash'] ?? '').toString(),
      putts: (json['putts'] as num?)?.toInt() ?? 0,
      avgDistanceMeters: (json['avgDistanceMeters'] as num?)?.toDouble() ?? 0,
      puttFactor: (json['puttFactor'] as num?)?.toDouble() ?? 0,
      distanceFactor: (json['distanceFactor'] as num?)?.toDouble() ?? 0,
      effectiveK: (json['effectiveK'] as num?)?.toDouble() ?? 0,
      players: players,
      createdAt:
          DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'ratingId': ratingId,
      'eventId': eventId,
      'eventPath': eventPath,
      'roundIndex': roundIndex,
      'format': format,
      'fieldSize': fieldSize,
      'resultsHash': resultsHash,
      'putts': putts,
      'avgDistanceMeters': avgDistanceMeters,
      'puttFactor': puttFactor,
      'distanceFactor': distanceFactor,
      'effectiveK': effectiveK,
      'players': <String, dynamic>{
        for (final MapEntry<String, FieldRatingPlayerAudit> e
            in players.entries)
          e.key: e.value.toJson(),
      },
      'createdAt': createdAt.toIso8601String(),
    };
  }
}
