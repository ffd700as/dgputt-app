import 'package:dgputt/models/hit_putt_data.dart';
import 'package:dgputt/models/date_model.dart';
import 'package:dgputt/utils/stats_array.dart';

/// Number of preceding months combined into the comparison series of a month or
/// a day.
const int monthlyCompareWindow = 3;

/// The stored node for the year of [date] in the aggregated `_totalStats` tree,
/// or null when that year has nothing in it.
Map<Object?, Object?>? yearNode(
  Map<String, dynamic>? totalUserData,
  DateTime date,
) {
  final node = totalUserData?['${date.year}'];
  return node is Map ? node : null;
}

/// The stored node for [month] in the aggregated `_totalStats` tree, or null
/// when that month has nothing in it.
Map<Object?, Object?>? monthNode(
  Map<String, dynamic>? totalUserData,
  DateTime month,
) {
  final node = yearNode(totalUserData, month)?['${month.month}'];
  return node is Map ? node : null;
}

/// The stored node for [day] in the aggregated `_totalStats` tree, or null when
/// that day has nothing in it.
Map<Object?, Object?>? dayNode(
  Map<String, dynamic>? totalUserData,
  DateTime day,
) {
  final node = monthNode(totalUserData, day)?['${day.day}'];
  return node is Map ? node : null;
}

/// The [monthlyCompareWindow] month nodes preceding [month] that exist.
///
/// `DateTime` does the year rollover, so December of the previous year needs no
/// special case.
Iterable<Map<Object?, Object?>> previousMonthNodes(
  Map<String, dynamic>? totalUserData,
  DateTime month,
) sync* {
  for (var back = 1; back <= monthlyCompareWindow; back++) {
    final node = monthNode(
      totalUserData,
      DateTime(month.year, month.month - back),
    );
    if (node != null) yield node;
  }
}

/// Sums [type] across the [monthlyCompareWindow] months preceding [dateModel].
/// Stored arrays (hitsPerDst/puttsPerDst) are summed element-wise, numbers are
/// added. Returns null when none of those months have data.
dynamic _sumPreviousMonths(
  Map<String, dynamic>? totalUserData,
  DateModel dateModel,
  String type,
) {
  List<int>? listTotal;
  num numTotal = 0;
  bool found = false;

  final nodes = previousMonthNodes(
    totalUserData,
    DateTime(dateModel.year, dateModel.month),
  );
  for (final node in nodes) {
    final value = node[type];
    if (value == null) continue;
    found = true;
    if (value is num) {
      numTotal += value;
      continue;
    }
    // Anything else here is a stored array, which arrives as a List or - when
    // its leading entries are missing - as a Map keyed by index.
    final values = statsArray(value);
    listTotal ??= <int>[];
    for (int i = 0; i < values.length; i++) {
      if (i < listTotal.length) {
        listTotal[i] += values[i];
      } else {
        listTotal.add(values[i]);
      }
    }
  }

  if (!found) return null;
  return listTotal ?? numTotal;
}

/// Safely gets nested data for a given level from user data map.
dynamic getNestedData(
  Map<String, dynamic>? totalUserData,
  String level,
  DateModel dateModel,
  String type, {
  bool previous = false,
}) {
  String year = dateModel.year.toString();
  String month = dateModel.month.toString();
  String day = dateModel.day.toString();

  switch (level) {
    case 'overall':
      return totalUserData?[type];
    case 'year':
      if (previous) {
        year = (int.parse(year) - 1).toString();
      }
      return totalUserData?[year]?[type];
    case 'month':
      if (previous) {
        return _sumPreviousMonths(totalUserData, dateModel, type);
      }
      if (totalUserData?[year] == null ||
          totalUserData?[year]?[month] == null) {
        return null;
      }
      return totalUserData?[year]?[month]?[type];
    case 'day':
      if (previous) {
        return _sumPreviousMonths(totalUserData, dateModel, type);
      }
      if (totalUserData?[year] == null ||
          totalUserData?[year]?[month] == null) {
        return null;
      }
      return totalUserData?[year]?[month]?[day]?[type];
    default:
      throw ArgumentError('Invalid level: $level');
  }
}

/// Generate chart data for a card. Call this from your widget!
List<HitPuttData> generateHitPuttChartData(
  Map<String, dynamic>? totalUserData,
  String level,
  DateModel dateModel,
  List<String> dst, {
  bool previous = false,
}) {
  // Normalised rather than cast: a sparse stored array comes back as a Map,
  // which a `List` read would throw on. An absent one stays empty, so "never
  // putted" still draws no chart instead of a row of zeroes.
  final List<int> hitsPerDst = statsArray(
    getNestedData(
      totalUserData,
      level,
      dateModel,
      'hitsPerDst',
      previous: previous,
    ),
  );
  final List<int> puttsPerDst = statsArray(
    getNestedData(
      totalUserData,
      level,
      dateModel,
      'puttsPerDst',
      previous: previous,
    ),
  );

  List<HitPuttData> chartData = [];
  int start = 0;
  int end = [
    11,
    hitsPerDst.length - 1,
    puttsPerDst.length - 1,
  ].reduce((a, b) => a < b ? a : b);

  if (end < start) return chartData;

  for (int i = start; i <= end; i++) {
    double? hitPercentage;
    if (puttsPerDst[i] != 0) {
      hitPercentage = (hitsPerDst[i] / puttsPerDst[i]) * 100;
    }

    chartData.add(
      HitPuttData(
        dst: dst[i],
        putts: puttsPerDst[i],
        hitPercentage: hitPercentage,
      ),
    );
  }

  return chartData;
}
