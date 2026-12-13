import 'package:intl/intl.dart';

class TimeService {
  returnDateAndTime(DateTime date) {
    final String dateAndTime =
        '${date.day}.${date.month}.${date.year} - ${date.hour}:${date.minute}';

    return dateAndTime;
  }

  returnDate(DateTime date) {
    final String dateOnly = '${date.day}.${date.month}.${date.year}';

    return dateOnly;
  }

  String returnMonthAndYear(DateTime date) {
    final DateFormat formatter = DateFormat('MMM yyyy');
    final String monthAndYear = formatter.format(date);
    return monthAndYear;
  }
}
