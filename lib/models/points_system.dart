/// How a league turns an event placing into standings points.
///
/// Two kinds: the standard Formula 1 table, or a table the admin defines.
/// Either way there is a floor, the least anyone gets for finishing an event.
enum PointsSystemKind {
  standard('standard'),
  custom('custom');

  const PointsSystemKind(this.key);

  /// What is stored on the league.
  final String key;
}

class PointsSystem {
  const PointsSystem({
    this.kind = PointsSystemKind.standard,
    this.floor = defaultFloor,
    this.customPoints = const <int>[],
  });

  /// Points for 1st place and down in the standard system.
  static const List<int> standardPoints = <int>[
    25,
    18,
    15,
    12,
    10,
    8,
    6,
    4,
    2,
    1,
  ];

  static const int defaultFloor = 1;
  static const int maxFloor = 10;
  static const int maxPlaces = 30;
  static const int maxPoints = 999;

  static const PointsSystem standard = PointsSystem();

  final PointsSystemKind kind;

  /// The least a player gets for finishing an event.
  final int floor;

  /// Points per place for a custom system, 1st place first. Unused by the
  /// standard system.
  final List<int> customPoints;

  bool get isCustom => kind == PointsSystemKind.custom;

  /// The table in use, 1st place first. Places beyond it get the floor.
  List<int> get table => isCustom ? customPoints : standardPoints;

  /// Points for [place] (1 is the winner). A player who did not finish
  /// the event gets nothing, whatever the floor.
  int pointsFor(int place, {required bool completed}) {
    if (!completed) return 0;
    final List<int> points = table;
    final int fromTable = place >= 1 && place <= points.length
        ? points[place - 1]
        : 0;
    return fromTable > floor ? fromTable : floor;
  }

  /// Why this system cannot be saved, or null when it can. Points must fall
  /// with each place, so a better placing never earns less.
  String? validate() {
    if (floor < 0 || floor > maxFloor) {
      return 'The minimum must be between 0 and $maxFloor.';
    }
    if (!isCustom) return null;
    if (customPoints.isEmpty) return 'Add at least one place.';
    if (customPoints.length > maxPlaces) {
      return 'At most $maxPlaces places can get points.';
    }
    for (int i = 0; i < customPoints.length; i++) {
      final int p = customPoints[i];
      if (p < 0 || p > maxPoints) {
        return 'Points must be between 0 and $maxPoints.';
      }
      if (i > 0 && p >= customPoints[i - 1]) {
        return 'Place ${i + 1} must get fewer points than place $i.';
      }
    }
    if (customPoints.last < floor) {
      return 'Place ${customPoints.length} must get at least the minimum '
          'of $floor.';
    }
    return null;
  }

  PointsSystem copyWith({
    PointsSystemKind? kind,
    int? floor,
    List<int>? customPoints,
  }) {
    return PointsSystem(
      kind: kind ?? this.kind,
      floor: floor ?? this.floor,
      customPoints: customPoints ?? this.customPoints,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'type': kind.key,
    'floor': floor,
    // Kept when the admin flips back to standard, so the table they built is
    // there when they flip again.
    if (customPoints.isNotEmpty) 'places': customPoints,
  };

  /// Reads what [toJson] wrote. Anything missing or unreadable becomes the
  /// standard system, so a league that never set one still has standings.
  factory PointsSystem.parse(Object? raw) {
    if (raw is! Map) return standard;
    final Object? rawFloor = raw['floor'];
    final int floor = rawFloor is num
        ? rawFloor.toInt().clamp(0, maxFloor)
        : defaultFloor;
    final Object? rawPlaces = raw['places'];
    final List<int> places = rawPlaces is Iterable
        ? <int>[
            for (final Object? p in rawPlaces)
              if (p is num) p.toInt(),
          ]
        : const <int>[];
    final PointsSystem parsed = PointsSystem(
      kind: raw['type'] == PointsSystemKind.custom.key
          ? PointsSystemKind.custom
          : PointsSystemKind.standard,
      floor: floor,
      customPoints: places,
    );
    // A custom table that cannot be used would award nothing sensible.
    if (parsed.isCustom && parsed.validate() != null) {
      return parsed.copyWith(kind: PointsSystemKind.standard);
    }
    return parsed;
  }

  /// One line for a settings row.
  String get summary {
    final String min = 'Minimum $floor';
    if (!isCustom) return 'Formula 1 · $min';
    return 'Custom · ${customPoints.length} places · $min';
  }
}
