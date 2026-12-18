import 'package:intl/intl.dart';

class TimeService {
  dynamic returnDateAndTime(DateTime date) {
    final String dateAndTime =
        '${date.day}.${date.month}.${date.year} - ${date.hour}:${date.minute}';

    return dateAndTime;
  }

  dynamic returnDate(DateTime date) {
    final String dateOnly = '${date.day}.${date.month}.${date.year}';

    return dateOnly;
  }

  String returnMonthAndYear(DateTime date) {
    final DateFormat formatter = DateFormat('MMM yyyy');
    final String monthAndYear = formatter.format(date);
    return monthAndYear;
  }
}
