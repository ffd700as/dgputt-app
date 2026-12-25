import 'package:dgputt/models/year_recap.dart';

/// The span a [Recap] covers.
enum RecapPeriod {
  day,
  month,
  year;

  /// First moment of the period containing [date].
  DateTime startOf(DateTime date) => switch (this) {
    day => DateTime(date.year, date.month, date.day),
    month => DateTime(date.year, date.month),
    year => DateTime(date.year),
  };

  /// First moment of the period [back] periods before the one containing
  /// [date]. `DateTime` does the rollover across days, months
  /// and years.
  DateTime before(DateTime date, {int back = 1}) => switch (this) {
    day => DateTime(date.year, date.month, date.day - back),
    month => DateTime(date.year, date.month - back),
    year => DateTime(date.year - back),
  };

  /// Key identifying the period containing [date], e.g. `2026-7`. Used to
  /// remember which recap has already been shown.
  String keyFor(DateTime date) => switch (this) {
    day => '${date.year}-${date.month}-${date.day}',
    month => '${date.year}-${date.month}',
    year => '${date.year}',
  };
}

/// What a recap's hit rates are measured against.
enum RecapComparison {
  /// The months before the recapped month, or before the day's own.
  previousMonths,

  /// The earlier days of the day's own month, for a player with no putts in
  /// the months before it.
  thisMonth,

  /// The year before the recapped year.
  previousYear,
}

/// One distance row of a [Recap].
///
/// [hitPctDelta] is only set when the period moved clearly away from the
/// player's baseline, up or down. Putt counts carry no comparison: how much you
/// practised a distance is a choice, not a result.
class RecapRow {
  const RecapRow({
    required this.distance,
    required this.putts,
    required this.hitPct,
    this.hitPctDelta,
    this.previousHitPct,
  });

  /// Distance label in the player's unit setting, e.g. `7m` or `23ft`.
  final String distance;

  /// Putts thrown from this distance during the period.
  final int putts;

  /// Hit rate for the period, 0–100.
  final double hitPct;

  /// Percentage points versus the baseline, when clearly changed. Negative for
  /// a drop.
  final double? hitPctDelta;

  /// The baseline's own hit rate, 0–100. Null without enough putts to say.
  final double? previousHitPct;

  /// [hitPctDelta] when it is a gain - all the shared image carries.
  double? get hitPctGain => (hitPctDelta ?? 0) > 0 ? hitPctDelta : null;
}

/// A period's putting summary, as shown in the recap popup and on its share
/// card. Built by `RecapService`; only exists for periods that clear the
/// volume gate, so every field here is worth showing.
class Recap {
  const Recap({
    required this.period,
    required this.start,
    required this.putts,
    required this.activity,
    required this.rows,
    this.puttsDelta,
    this.activityDelta,
    this.comparison,
    this.year,
  });

  final RecapPeriod period;

  /// First day of the period being recapped.
  final DateTime start;

  /// Total putts thrown in the period.
  final int putts;

  /// How often the player putted: rounds played for a day, days with at least
  /// one putt for anything longer.
  final int activity;

  /// Extra putts versus the previous period, when up on it.
  final int? puttsDelta;

  /// Extra [activity] versus the previous period, when up on it.
  final int? activityDelta;

  /// What the [rows] are measured against. Null with nothing to compare with.
  final RecapComparison? comparison;

  /// The rest of the yearly recap's story. Only set for a year.
  final YearRecap? year;

  /// Distance breakdown, shortest first.
  final List<RecapRow> rows;

  /// The last day of the period - the recap's "as of" date, used as the share
  /// card's date stamp.
  DateTime get endDate {
    final next = period.before(start, back: -1);
    return DateTime(next.year, next.month, next.day - 1);
  }

  /// The period [puttsDelta] and [activityDelta] are measured against. Named on
  /// the card rather than called "last month": a recap is read weeks or months
  /// after the fact, and often on someone else's feed, where "last month" means
  /// whatever month the reader is in.
  DateTime get previousStart => period.before(start);

  /// Key identifying this period, see [RecapPeriod.keyFor].
  String get key => period.keyFor(start);
}
