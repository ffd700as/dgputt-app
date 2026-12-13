class MatchRatingAudit {
  const MatchRatingAudit({
    required this.matchId,
    required this.playerAId,
    required this.playerBId,
    required this.ratingAOld,
    required this.ratingBOld,
    required this.ratingANew,
    required this.ratingBNew,
    required this.expectedA,
    required this.expectedB,
    required this.actualA,
    required this.actualB,
    required this.putts,
    required this.avgDistanceMeters,
    required this.puttFactor,
    required this.distanceFactor,
    required this.effectiveK,
    required this.confidenceA,
    required this.confidenceB,
    required this.rawDeltaA,
    required this.rawDeltaB,
    required this.roundedDeltaA,
    required this.roundedDeltaB,
    required this.createdAt,
  });

  final String matchId;
  final String playerAId;
  final String playerBId;
  final int ratingAOld;
  final int ratingBOld;
  final int ratingANew;
  final int ratingBNew;
  final double expectedA;
  final double expectedB;
  final double actualA;
  final double actualB;
  final int putts;
  final double avgDistanceMeters;
  final double puttFactor;
  final double distanceFactor;
  final double effectiveK;
  final double confidenceA;
  final double confidenceB;
  final double rawDeltaA;
  final double rawDeltaB;
  final int roundedDeltaA;
  final int roundedDeltaB;
  final DateTime createdAt;

  factory MatchRatingAudit.fromJson(Map<dynamic, dynamic> json) {
    return MatchRatingAudit(
      matchId: (json['matchId'] ?? '').toString(),
      playerAId: (json['playerAId'] ?? '').toString(),
      playerBId: (json['playerBId'] ?? '').toString(),
      ratingAOld: (json['ratingAOld'] as num?)?.toInt() ?? 0,
      ratingBOld: (json['ratingBOld'] as num?)?.toInt() ?? 0,
      ratingANew: (json['ratingANew'] as num?)?.toInt() ?? 0,
      ratingBNew: (json['ratingBNew'] as num?)?.toInt() ?? 0,
      expectedA: (json['expectedA'] as num?)?.toDouble() ?? 0,
      expectedB: (json['expectedB'] as num?)?.toDouble() ?? 0,
      actualA: (json['actualA'] as num?)?.toDouble() ?? 0,
      actualB: (json['actualB'] as num?)?.toDouble() ?? 0,
      putts: (json['putts'] as num?)?.toInt() ?? 0,
      avgDistanceMeters: (json['avgDistanceMeters'] as num?)?.toDouble() ?? 0,
      puttFactor: (json['puttFactor'] as num?)?.toDouble() ?? 0,
      distanceFactor: (json['distanceFactor'] as num?)?.toDouble() ?? 0,
      effectiveK: (json['effectiveK'] as num?)?.toDouble() ?? 0,
      confidenceA: (json['confidenceA'] as num?)?.toDouble() ?? 0,
      confidenceB: (json['confidenceB'] as num?)?.toDouble() ?? 0,
      rawDeltaA: (json['rawDeltaA'] as num?)?.toDouble() ?? 0,
      rawDeltaB: (json['rawDeltaB'] as num?)?.toDouble() ?? 0,
      roundedDeltaA: (json['roundedDeltaA'] as num?)?.toInt() ?? 0,
      roundedDeltaB: (json['roundedDeltaB'] as num?)?.toInt() ?? 0,
      createdAt:
          DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'matchId': matchId,
      'playerAId': playerAId,
      'playerBId': playerBId,
      'ratingAOld': ratingAOld,
      'ratingBOld': ratingBOld,
      'ratingANew': ratingANew,
      'ratingBNew': ratingBNew,
      'expectedA': expectedA,
      'expectedB': expectedB,
      'actualA': actualA,
      'actualB': actualB,
      'putts': putts,
      'avgDistanceMeters': avgDistanceMeters,
      'puttFactor': puttFactor,
      'distanceFactor': distanceFactor,
      'effectiveK': effectiveK,
      'confidenceA': confidenceA,
      'confidenceB': confidenceB,
      'rawDeltaA': rawDeltaA,
      'rawDeltaB': rawDeltaB,
      'roundedDeltaA': roundedDeltaA,
      'roundedDeltaB': roundedDeltaB,
      'createdAt': createdAt.toIso8601String(),
    };
  }
}
