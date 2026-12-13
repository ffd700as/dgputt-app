/// Month naming for the monthly recap.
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

/// Full month name for [date], e.g. `July`.
String monthName(DateTime date) => _monthNames[date.month - 1];
