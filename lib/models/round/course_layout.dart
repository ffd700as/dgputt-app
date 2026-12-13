import 'course.dart';

class HoleSpec {
  final int par;
  final int? distM;
  final int? distFt;
  final String? notes;

  const HoleSpec({required this.par, this.distM, this.distFt, this.notes});

  factory HoleSpec.fromJson(Map<String, dynamic> json) => HoleSpec(
    par: json['par'] as int,
    distM: json['distM'] as int?,
    distFt: json['distFt'] as int?,
    notes: json['notes'] as String?,
  );

  Map<String, dynamic> toJson() => {
    'par': par,
    if (distM != null) 'distM': distM,
    if (distFt != null) 'distFt': distFt,
    if (notes != null) 'notes': notes,
  };
}

class CourseLayout {
  String id;
  String courseId;
  String name;
  Map<int, HoleSpec> holes;
  int holeCount;
  int parTotal;
  DateTime validFrom;
  DateTime? validTo;
  String status; // active|deprecated|draft
  int version;
  String createdBy;
  DateTime createdAt;
  CourseStats? stats;

  CourseLayout({
    required this.id,
    required this.courseId,
    required this.name,
    required this.holes,
    required this.holeCount,
    required this.parTotal,
    required this.validFrom,
    this.validTo,
    required this.status,
    required this.version,
    required this.createdBy,
    required this.createdAt,
    this.stats,
  });

  factory CourseLayout.fromJson(Map<String, dynamic> json) {
    final holesJson = json['holes'] as Map<String, dynamic>? ?? {};
    final holes = <int, HoleSpec>{};
    holesJson.forEach((key, value) {
      final hole = int.tryParse(key);
      if (hole != null) {
        holes[hole] = HoleSpec.fromJson(Map<String, dynamic>.from(value));
      }
    });
    return CourseLayout(
      id: json['id'] as String,
      courseId: json['courseId'] as String,
      name: json['name'] as String,
      holes: holes,
      holeCount: json['holeCount'] as int? ?? holes.length,
      parTotal:
          json['parTotal'] as int? ??
          holes.values.fold<int>(0, (sum, h) => sum + h.par),
      validFrom: DateTime.parse(json['validFrom'] as String),
      validTo: json['validTo'] != null ? DateTime.parse(json['validTo']) : null,
      status: json['status'] as String? ?? 'active',
      version: json['version'] as int? ?? 1,
      createdBy: json['createdBy'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      stats: json['stats'] != null
          ? CourseStats.fromJson(Map<String, dynamic>.from(json['stats']))
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'courseId': courseId,
    'name': name,
    'holes': holes.map((k, v) => MapEntry(k.toString(), v.toJson())),
    'holeCount': holeCount,
    'parTotal': parTotal,
    'validFrom': validFrom.toIso8601String(),
    if (validTo != null) 'validTo': validTo!.toIso8601String(),
    'status': status,
    'version': version,
    'createdBy': createdBy,
    'createdAt': createdAt.toIso8601String(),
    if (stats != null) 'stats': stats!.toJson(),
  };
}
