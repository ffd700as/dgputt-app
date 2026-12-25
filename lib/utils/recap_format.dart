import 'package:dgputt/models/recap.dart';
import 'package:dgputt/models/year_recap.dart';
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

/// The months from [first] to [last], e.g. `January to April`, with the years
/// when they differ.
String recapMonthSpan(DateTime first, DateTime last) {
  if (first.year != last.year) {
    return '${recapMonthName(first.month)} ${first.year} to '
        '${recapMonthName(last.month)} ${last.year}';
  }
  return first.month == last.month
      ? recapMonthName(first.month)
      : '${recapMonthName(first.month)} to ${recapMonthName(last.month)}';
}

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

extension YearRecapLabels on YearRecap {
  /// What [keyScore] is.
  String get keyScoreName => c1x == null ? 'Hits' : 'C1X';
}

extension YearRecapDistanceLabels on YearRecapDistance {
  /// E.g. `5.8m` or `19ft`, as Progress Totals writes it.
  String get label => _format(value);

  /// The size of [delta], e.g. `0.4m`.
  String? get deltaLabel => delta == null ? null : _format(delta!.abs());

  String _format(double value) =>
      isFeet ? '${value.toStringAsFixed(0)}ft' : '${value.toStringAsFixed(1)}m';
}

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
  /// shared image. [gain] is how much it rose, if it did.
  List<({String label, String value, String? gain})> get yearHighlights {
    final year = this.year;
    if (year == null) return const [];
    final score = year.keyScore;
    final ninetyPct = year.ninetyPctDistance;
    final improved = mostImproved;
    return [
      (label: 'Days putted', value: '$activity', gain: null),
      if (score != null)
        (
          label: year.keyScoreName,
          value: '${score.pct.round()}%',
          gain: (score.delta ?? 0) > 0 ? '${score.delta}%' : null,
        ),
      if (ninetyPct != null)
        (
          label: '90% distance',
          value: ninetyPct.label,
          gain: (ninetyPct.delta ?? 0) > 0 ? ninetyPct.deltaLabel : null,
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
          gain: '${improved.hitPctGain!.round()}%',
        ),
    ];
  }

  bool get _isDay => period == RecapPeriod.day;
}
