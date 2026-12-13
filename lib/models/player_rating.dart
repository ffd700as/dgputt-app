class PlayerRating {
  const PlayerRating({
    required this.playerId,
    required this.rating,
    required this.ratedMatchesPlayed,
    required this.provisionalConfidence,
    required this.createdAt,
    required this.updatedAt,
    this.lastRatedAt,
  });

  final String playerId;
  final int rating;
  final int ratedMatchesPlayed;
  final double provisionalConfidence;
  final DateTime? lastRatedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  factory PlayerRating.fromJson(String playerId, Map<dynamic, dynamic> json) {
    return PlayerRating(
      playerId: playerId,
      rating: (json['rating'] as num?)?.toInt() ?? 1500,
      ratedMatchesPlayed: (json['ratedMatchesPlayed'] as num?)?.toInt() ?? 0,
      provisionalConfidence:
          (json['provisionalConfidence'] as num?)?.toDouble() ?? 0.1,
      lastRatedAt: _parseDateTime(json['lastRatedAt']),
      createdAt: _parseDateTime(json['createdAt']) ?? DateTime.now(),
      updatedAt: _parseDateTime(json['updatedAt']) ?? DateTime.now(),
    );
  }

  static DateTime? _parseDateTime(dynamic value) {
    if (value == null) return null;
    if (value is int) {
      return DateTime.fromMillisecondsSinceEpoch(value);
    }
    if (value is String && value.isNotEmpty) {
      return DateTime.tryParse(value);
    }
    return null;
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'playerId': playerId,
      'rating': rating,
      'ratedMatchesPlayed': ratedMatchesPlayed,
      'provisionalConfidence': provisionalConfidence,
      'lastRatedAt': lastRatedAt?.toIso8601String(),
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }
}
