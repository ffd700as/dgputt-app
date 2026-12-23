import 'package:dgputt/models/recap.dart';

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

/// Name of the [period] starting at [start], e.g. `July` or `2026`.
String recapPeriodName(RecapPeriod period, DateTime start) => switch (period) {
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
  String get puttsLabel => 'PUTTS IN ${periodName.toUpperCase()}';

  /// How often the player putted, e.g. `18 days`.
  String get activityCount => '$activity ${activity == 1 ? 'day' : 'days'}';

  /// [activityCount] as a statement, e.g. `18 days putted`.
  String get activityLabel => '$activityCount putted';
}
