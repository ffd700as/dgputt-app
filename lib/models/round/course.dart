class CourseStats {
  final int rounds;
  final int putts;
  final int hits;

  const CourseStats({this.rounds = 0, this.putts = 0, this.hits = 0});

  factory CourseStats.fromJson(Map<String, dynamic> json) => CourseStats(
    rounds: json['rounds'] ?? 0,
    putts: json['putts'] ?? 0,
    hits: json['hits'] ?? 0,
  );

  Map<String, dynamic> toJson() => {
    'rounds': rounds,
    'putts': putts,
    'hits': hits,
  };

  @override
  String toString() =>
      'CourseStats(rounds: $rounds, putts: $putts, hits: $hits)';
}

class Course {
  String id;
  String name;
  String nameLc;
  String? country;
  String? city;
  String creator;
  DateTime createdAt;
  String status; // active|hidden|merged
  CourseStats? stats;
  String? defaultLayoutId;

  Course({
    required this.id,
    required this.name,
    required this.nameLc,
    this.country,
    this.city,
    required this.creator,
    required this.createdAt,
    this.status = 'active',
    this.stats,
    this.defaultLayoutId,
  });

  factory Course.fromJson(Map<String, dynamic> json) {
    return Course(
      id: json['id'] as String,
      name: json['name'] as String,
      nameLc:
          json['nameLc'] as String? ?? (json['name'] as String).toLowerCase(),
      country: json['country'] as String?,
      city: json['city'] as String?,
      creator: json['createdBy'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      status: json['status'] as String? ?? 'active',
      stats: json['stats'] != null
          ? CourseStats.fromJson(Map<String, dynamic>.from(json['stats']))
          : null,
      defaultLayoutId: json['defaultLayoutId'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'nameLc': nameLc,
    if (country != null) 'country': country,
    if (city != null) 'city': city,
    'createdBy': creator,
    'createdAt': createdAt.toIso8601String(),
    'status': status,
    if (stats != null) 'stats': stats!.toJson(),
    if (defaultLayoutId != null) 'defaultLayoutId': defaultLayoutId,
  };

  @override
  String toString() {
    return 'Course(id: $id, name: $name, nameLc: $nameLc, country: $country, city: $city, creator: $creator, createdAt: $createdAt, status: $status, stats: $stats, defaultLayoutId: $defaultLayoutId)';
  }
}
