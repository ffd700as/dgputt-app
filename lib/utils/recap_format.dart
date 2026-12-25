import 'package:dgputt/models/recap.dart';
import 'package:dgputt/services/data/totals_chart_helper.dart';

/// Naming for the recaps.
///
/// Deliberately English-only rather than locale-formatted, for the same reason
/// `ShareCardShell` spells its dates out: the card is a shared image that must
/// read identically for everyone who sees it, not app chrome that follows the
/// viewer's locale. The popup uses the same names so the two never disagree.
const List<String> _monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// Full name of [month], 1-12.
String recapMonthName(int month) => _monthNames[month - 1];

const List<String> _weekdayNames = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// Name of [weekday], a [DateTime.weekday].
String recapWeekdayName(int weekday) => _weekdayNames[weekday - 1];

/// [value] with its thousands apart, e.g. `8 640`. The space doesn't break.
String recapNumber(int value) => value.toString().replaceAllMapped(
  RegExp(r'(?<=\d)(?=(\d{3})+$)'),
  (_) => '\u00A0',
);

/// Name of the [period] starting at [start], e.g. `23 December`, `July` or
/// `2026`.
String recapPeriodName(RecapPeriod period, DateTime start) => switch (period) {
  RecapPeriod.day => '${start.day} ${_monthNames[start.month - 1]}',
  RecapPeriod.month => _monthNames[start.month - 1],
  RecapPeriod.year => '${start.year}',
};

/// What a [Recap] says about itself, shared by the card, the popup and the
/// link so the three never disagree.
extension RecapLabels on Recap {
  /// The recapped period, e.g. `July`.
  String get periodName => recapPeriodName(period, start);

  /// The period the comparisons are measured against, e.g. `June`.
  String get previousName => recapPeriodName(period, previousStart);

  /// The badge, e.g. `July recap`.
  String get title => '$periodName recap';

  /// The big number. Only a year's gets long enough to need its thousands
  /// apart.
  String get puttsText => countText(putts);

  /// The gain on the period before, written like [puttsText].
  String get puttsDeltaText => countText(puttsDelta ?? 0);

  /// A putt count in the recap, written like [puttsText].
  String countText(int value) =>
      period == RecapPeriod.year ? recapNumber(value) : '$value';

  /// What the big number counts, e.g. `PUTTS IN JULY`.
  String get puttsLabel =>
      'PUTTS ${_isDay ? 'ON' : 'IN'} ${periodName.toUpperCase()}';

  /// How often the player putted, e.g. `18 days`, or `5 rounds` for a day.
  String get activityCount =>
      '$activity ${_isDay ? 'round' : 'day'}${activity == 1 ? '' : 's'}';

  /// [activityCount] as a statement, e.g. `18 days putted`.
  String get activityLabel => '$activityCount ${_isDay ? 'played' : 'putted'}';

  /// Heading for the hit-rate changes, e.g. `VS 3 MO.`, `VS DEC` or `VS 2025`.
  /// Null when there is nothing to compare with.
  String? get comparisonLabel => switch (comparison) {
    null => null,
    RecapComparison.previousMonths => 'VS $monthlyCompareWindow MO.',
    RecapComparison.thisMonth =>
      'VS ${_monthNames[start.month - 1].substring(0, 3).toUpperCase()}',
    RecapComparison.previousYear => 'VS $previousName',
  };

  /// The distance whose hit rate rose the most, if any did.
  RecapRow? get mostImproved {
    RecapRow? best;
    for (final row in rows) {
      final gain = row.hitPctGain;
      if (gain != null && gain > (best?.hitPctGain ?? 0)) best = row;
    }
    return best;
  }

  /// The year in a few lines, for the last page of the yearly recap and its
  /// shared image. [gain] is a rise in percentage points.
  List<({String label, String value, double? gain})> get yearHighlights {
    final year = this.year;
    if (year == null) return const [];
    final hitPct = year.hitPct;
    final hitPctDelta = year.hitPctDelta ?? 0;
    final improved = mostImproved;
    return [
      (label: 'Days putted', value: '$activity', gain: null),
      if (hitPct != null)
        (
          label: 'Hits',
          value: '${hitPct.round()}%',
          gain: hitPctDelta > 0 ? hitPctDelta.toDouble() : null,
        ),
      if (year.longestStreak > 1)
        (
          label: 'Longest streak',
          value: '${year.longestStreak} days',
          gain: null,
        ),
      (label: 'Top month', value: recapMonthName(year.topMonth), gain: null),
      if (year.games.isNotEmpty)
        (label: 'Top game', value: year.games.first.game.name, gain: null),
      if (improved != null)
        (
          label: 'Most improved',
          value: improved.distance,
          gain: improved.hitPctGain,
        ),
    ];
  }

  bool get _isDay => period == RecapPeriod.day;
}
