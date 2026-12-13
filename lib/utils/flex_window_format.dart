import 'package:intl/intl.dart';

/// Text for a Flex event's playing window. Pure, so the cards, the event
/// screen and the forms all word it the same way.
class FlexWindowFormat {
  const FlexWindowFormat._();

  /// A point in the window, like "Mon 8 Dec 23:59".
  static String dateTime(DateTime value) =>
      DateFormat('E d MMM HH:mm').format(value);

  /// The whole window, like "1 Dec 18:00 to 8 Dec 23:59". Without an end it
  /// is open, ended only by the TD.
  static String window(DateTime start, DateTime? end) {
    final String from = DateFormat('d MMM HH:mm').format(start);
    if (end == null) return 'From $from, no end time';
    return '$from to ${DateFormat('d MMM HH:mm').format(end)}';
  }

  /// Time left before the end, like "Ends in 2d 4h", or "Ended" once past.
  static String endsIn(DateTime end, DateTime now) {
    final Duration left = end.difference(now);
    if (left <= Duration.zero) return 'Ended';
    if (left.inDays >= 1) {
      return 'Ends in ${left.inDays}d ${left.inHours % 24}h';
    }
    if (left.inHours >= 1) {
      return 'Ends in ${left.inHours}h ${left.inMinutes % 60}m';
    }
    return 'Ends in ${left.inMinutes < 1 ? 1 : left.inMinutes}m';
  }
}
