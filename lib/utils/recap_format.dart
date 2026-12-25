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

  bool get _isDay => period == RecapPeriod.day;
}
