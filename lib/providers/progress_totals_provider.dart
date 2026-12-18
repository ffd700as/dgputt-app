import 'package:material_ui/material_ui.dart';
import 'package:dgputt/models/date_model.dart';
import 'package:dgputt/models/hit_putt_data.dart';
import 'package:dgputt/services/data/totals_chart_helper.dart';
import 'package:dgputt/providers/progress_provider.dart';
import 'package:dgputt/utils/futures.dart';

class ProgressTotalsCardProvider extends ChangeNotifier {
  final ProgressProvider totalsDataProvider;
  String level;
  DateModel dateModel;

  ProgressTotalsCardProvider({
    required this.totalsDataProvider,
    required this.level,
    required this.dateModel,
  });

  void setLevel(String l) {
    level = l;
    notifyListeners();
  }

  void setDateModel(DateModel dm) {
    dateModel = dm;
    notifyListeners();
  }

  dynamic getData(String type, {bool previous = false}) {
    final data = totalsDataProvider.totalUserData;
    if (data == null) {
      return type == 'hitsPerDst' || type == 'puttsPerDst' ? [] : 0;
    }
    String year = dateModel.year.toString();
    String month = dateModel.month.toString();
    String day = dateModel.day.toString();

    if (previous && month == '1') {
      year = (int.parse(year) - 1).toString();
      month = '12';
    } else if (previous) {
      month = (int.parse(month) - 1).toString();
    }

    dynamic result;
    switch (level) {
      case 'overall':
        result = data[type];
        break;
      case 'year':
        result = data[year]?[type];
        break;
      case 'month':
        result = data[year]?[month]?[type];
        break;
      case 'day':
        result = data[year]?[month]?[day]?[type];
        break;
      default:
        throw ArgumentError('Invalid level: $level');
    }

    if (result == null) {
      return type == 'hitsPerDst' || type == 'puttsPerDst' ? [] : 0;
    }
    return result;
  }

  List<HitPuttData> generateChartData(
    List<String> dst, {
    bool previous = false,
  }) {
    return generateHitPuttChartData(
      totalsDataProvider.totalUserData ?? {},
      level,
      dateModel,
      List<String>.from(dst),
      previous: previous,
    );
  }

  String generatePath() {
    if (level == 'overall') {
      return '';
    } else if (level == 'year') {
      return dateModel.year.toString();
    } else if (level == 'month') {
      return '${dateModel.year}/${dateModel.month}';
    } else if (level == 'day') {
      return '${dateModel.year}/${dateModel.month}/${dateModel.day}';
    } else {
      throw ArgumentError('Invalid level: $level');
    }
  }

  /// Returns a list of yearly stats with columns: year, putts, c1core, c1edge, c1x
  List<Map<String, dynamic>> generateYearlyStats(List<String> dst) {
    final data = totalsDataProvider.totalUserData;
    if (data == null) return [];
    final List<Map<String, dynamic>> result = [];
    // Find all years in data (keys that are 4-digit numbers)
    for (final key in data.keys) {
      final bool isYearKey = key.length == 4 && int.tryParse(key) != null;
      if (isYearKey) {
        final yearData = data[key];
        if (yearData == null) continue;
        // Read putts, c1core, c1edge, c1x directly from yearData
        final putts = yearData['putts'] ?? 0;
        final c1coreRaw = c1CoreScore(
          yearData['hitsPerDst'],
          yearData['puttsPerDst'],
        );
        final c1core = c1coreRaw == null ? null : c1coreRaw.toDouble() / 100;

        final c1edgeRaw = c1EdgeScore(
          yearData['hitsPerDst'],
          yearData['puttsPerDst'],
        );
        final c1edge = c1edgeRaw == null ? null : c1edgeRaw.toDouble() / 100;

        final c1xRaw = c1xScore(
          yearData['hitsPerDst'],
          yearData['puttsPerDst'],
        );
        final c1x = c1xRaw == null ? null : c1xRaw.toDouble() / 100;
        // Only include if there is any putts data or c1 stats
        if (putts != 0 || c1core != 0 || c1edge != 0 || c1x != 0) {
          result.add({
            'year': key,
            'putts': putts,
            'c1core': c1core,
            'c1edge': c1edge,
            'c1x': c1x,
          });
        }
      }
    }
    // Sort by year ascending
    result.sort((a, b) => a['year'].compareTo(b['year']));
    return result;
  }

  /// Returns a list of monthly stats for a given year with columns: month, putts, c1core, c1edge, c1x
  List<Map<String, dynamic>> generateMonthlyStats(List<String> dst, int year) {
    final data = totalsDataProvider.totalUserData;
    if (data == null) return [];
    final yearStr = year.toString();
    final yearData = data[yearStr];
    if (yearData == null) return [];
    final List<Map<String, dynamic>> result = [];
    // Iterate months from 1 to 12
    for (int monthNum = 1; monthNum <= 12; monthNum++) {
      final monthKey = monthNum.toString();
      final monthData = yearData[monthKey];
      if (monthData != null) {
        final putts = monthData['putts'] ?? 0;
        final c1coreRaw = c1CoreScore(
          monthData['hitsPerDst'],
          monthData['puttsPerDst'],
        );
        final c1core = c1coreRaw == null ? null : c1coreRaw.toDouble() / 100;
        final c1edgeRaw = c1EdgeScore(
          monthData['hitsPerDst'],
          monthData['puttsPerDst'],
        );
        final c1edge = c1edgeRaw == null ? null : c1edgeRaw.toDouble() / 100;
        final c1xRaw = c1xScore(
          monthData['hitsPerDst'],
          monthData['puttsPerDst'],
        );
        final c1x = c1xRaw == null ? null : c1xRaw.toDouble() / 100;
        result.add({
          'month': monthKey,
          'putts': putts,
          'c1core': c1core,
          'c1edge': c1edge,
          'c1x': c1x,
        });
      } else {
        result.add({
          'month': monthKey,
          'putts': 0,
          'c1core': null,
          'c1edge': null,
          'c1x': null,
        });
      }
    }
    // Sort by month ascending (as int)
    result.sort(
      (a, b) => int.parse(a['month']).compareTo(int.parse(b['month'])),
    );

    return result;
  }
}
