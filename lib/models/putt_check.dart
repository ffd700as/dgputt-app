/// One throw as TechDisc measured it.
///
/// Below 10 mph TechDisc sends the speed only, so every other number can be
/// missing. See https://api.techdisc.com/v2/docs.
class TechDiscThrow {
  const TechDiscThrow({
    required this.id,
    required this.throwTime,
    this.speedMph,
    this.spinRpm,
    this.wobble,
    this.noseAngle,
    this.hyzerAngle,
    this.launchAngle,
  });

  final String id;

  /// Epoch milliseconds on TechDisc's clock.
  final int throwTime;
  final double? speedMph;

  /// Signed: positive is clockwise seen from above.
  final double? spinRpm;
  final double? wobble;
  final double? noseAngle;
  final double? hyzerAngle;
  final double? launchAngle;

  factory TechDiscThrow.fromJson(Map<dynamic, dynamic> json) {
    double? number(String key) => (json[key] as num?)?.toDouble();
    return TechDiscThrow(
      id: json['id'] as String,
      throwTime: (json['throwTime'] as num).toInt(),
      speedMph: number('speedMph'),
      spinRpm: number('spinRpm'),
      wobble: number('wobble'),
      noseAngle: number('noseAngle'),
      hyzerAngle: number('hyzerAngle'),
      launchAngle: number('launchAngle'),
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'throwTime': throwTime,
    'speedMph': ?speedMph,
    'spinRpm': ?spinRpm,
    'wobble': ?wobble,
    'noseAngle': ?noseAngle,
    'hyzerAngle': ?hyzerAngle,
    'launchAngle': ?launchAngle,
  };
}

/// The numbers a putt check compares, in the order they are shown.
enum PuttMetric {
  speed('Speed', 1),
  spin('Spin', 0),
  wobble('Wobble', 1),
  nose('Nose angle', 1),
  hyzer('Hyzer angle', 1),
  launch('Launch angle', 1);

  const PuttMetric(this.label, this.decimals);

  final String label;
  final int decimals;

  static const double _kmhPerMph = 1.609344;

  /// The value to show, or null when TechDisc did not measure it.
  double? valueOf(TechDiscThrow data, {required bool metric}) => switch (this) {
    PuttMetric.speed =>
      data.speedMph == null ? null : data.speedMph! * (metric ? _kmhPerMph : 1),
    // The sign only tells which way the disc turns.
    PuttMetric.spin => data.spinRpm?.abs(),
    PuttMetric.wobble => data.wobble,
    PuttMetric.nose => data.noseAngle,
    PuttMetric.hyzer => data.hyzerAngle,
    PuttMetric.launch => data.launchAngle,
  };

  String unit({required bool metric}) => switch (this) {
    PuttMetric.speed => metric ? ' km/h' : ' mph',
    PuttMetric.spin => ' rpm',
    _ => '°',
  };

  String format(double? value, {required bool metric}) => value == null
      ? '–'
      : '${value.toStringAsFixed(decimals)}${unit(metric: metric)}';
}

class PuttCheckPutt {
  const PuttCheckPutt({required this.made, this.data});

  final bool made;

  /// Null when the player logged the putt without a TechDisc reading.
  final TechDiscThrow? data;

  factory PuttCheckPutt.fromJson(Map<dynamic, dynamic> json) => PuttCheckPutt(
    made: json['made'] == true,
    data: json['throw'] is Map
        ? TechDiscThrow.fromJson(json['throw'] as Map)
        : null,
  );

  Map<String, Object?> toJson() => {'made': made, 'throw': ?data?.toJson()};
}

class PuttCheckSession {
  const PuttCheckSession({
    required this.distanceIndex,
    required this.date,
    required this.putts,
  });

  static const int length = 20;

  /// Index into `SettingsProvider.meterDstFull` / `feetDstFull`.
  final int distanceIndex;
  final DateTime date;
  final List<PuttCheckPutt> putts;

  int get makes => putts.where((p) => p.made).length;

  /// Average of [metric] over the makes or the misses, and how many putts it
  /// is based on. The average is null when none of them were measured.
  ({double? average, int count}) averageOf(
    PuttMetric metric, {
    required bool made,
    required bool metricUnits,
  }) {
    final values = [
      for (final putt in putts)
        if (putt.made == made && putt.data != null)
          ?metric.valueOf(putt.data!, metric: metricUnits),
    ];
    return (
      average: values.isEmpty
          ? null
          : values.reduce((a, b) => a + b) / values.length,
      count: values.length,
    );
  }

  factory PuttCheckSession.fromJson(Map<dynamic, dynamic> json) =>
      PuttCheckSession(
        distanceIndex: (json['distanceIndex'] as num).toInt(),
        date: DateTime.fromMillisecondsSinceEpoch(
          (json['date'] as num).toInt(),
        ),
        putts: [
          for (final putt in (json['putts'] as List? ?? const []))
            PuttCheckPutt.fromJson(putt as Map),
        ],
      );

  Map<String, Object?> toJson() => {
    'distanceIndex': distanceIndex,
    'date': date.millisecondsSinceEpoch,
    'putts': [for (final putt in putts) putt.toJson()],
  };
}
