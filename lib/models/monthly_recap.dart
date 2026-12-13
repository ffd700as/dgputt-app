/// One distance row of a [MonthlyRecap].
///
/// [hitPctDelta] is only set when the month improved on the player's rolling
/// baseline by a clear margin - the recap reports progress, so a flat or worse
/// distance simply carries no comparison. Putt counts carry none either way:
/// how much you practised a distance is a choice, not a result.
class MonthlyRecapRow {
  const MonthlyRecapRow({
    required this.distance,
    required this.putts,
    required this.hitPct,
    this.hitPctDelta,
  });

  /// Distance label in the player's unit setting, e.g. `7m` or `23ft`.
  final String distance;

  /// Putts thrown from this distance during the month.
  final int putts;

  /// Hit rate for the month, 0–100.
  final double hitPct;

  /// Percentage points gained versus the rolling baseline, when clearly up.
  final double? hitPctDelta;
}

/// A month's putting summary, as shown in the recap popup and on its share
/// card. Built by `MonthlyRecapService`; only exists for months that clear the
/// volume gate, so every field here is worth showing.
class MonthlyRecap {
  const MonthlyRecap({
    required this.month,
    required this.putts,
    required this.days,
    required this.rows,
    this.puttsDelta,
    this.daysDelta,
  });

  /// First day of the month being recapped.
  final DateTime month;

  /// Total putts thrown in the month.
  final int putts;

  /// Days in the month with at least one putt.
  final int days;

  /// Extra putts versus the previous month, when up on it.
  final int? puttsDelta;

  /// Extra putting days versus the previous month, when up on it.
  final int? daysDelta;

  /// Distance breakdown, shortest first.
  final List<MonthlyRecapRow> rows;

  /// The last moment of the month - the recap's "as of" date, used as the
  /// share card's date stamp.
  DateTime get endOfMonth => DateTime(
    month.year,
    month.month + 1,
    1,
  ).subtract(const Duration(days: 1));

  /// The month [puttsDelta] and [daysDelta] are measured against. Named on the
  /// card rather than called "last month": a recap is read weeks or months
  /// after the fact, and often on someone else's feed, where "last month" means
  /// whatever month the reader is in.
  DateTime get previousMonth => DateTime(month.year, month.month - 1);

  /// Key identifying this month, e.g. `2026-7`. Used to remember which recap
  /// has already been shown.
  String get key => keyFor(month);

  /// [key] for a month there is no recap for yet - the trigger has to ask
  /// whether a month has been shown before it knows if it qualifies.
  static String keyFor(DateTime month) => '${month.year}-${month.month}';
}
