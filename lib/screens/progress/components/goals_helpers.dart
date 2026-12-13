/// Helper functions for calculating user progress metrics such as streaks, putts, and goals.
/// Calculates the current and record streak of days with putts from user stats.
///
/// The [stats] parameter is a nested map containing year, month, day, and putt data.
/// Returns a map with 'current' and 'record' streak counts.
///
/// The function extracts all dates where putts were made, sorts them, and then calculates
/// consecutive day streaks. The current streak is reset if the last date is not today or yesterday.
Map<String, int> calculateStreaks(Map? stats) {
  bool isConsecutiveDay(DateTime a, DateTime b) {
    final dateA = DateTime.utc(a.year, a.month, a.day);
    final dateB = DateTime.utc(b.year, b.month, b.day);
    return dateB.difference(dateA).inDays == 1;
  }

  if (stats == null) return {'current': 0, 'record': 0};
  List<DateTime> dates = [];
  stats.forEach((year, months) {
    if (months is Map) {
      months.forEach((month, days) {
        if (days is Map) {
          days.forEach((day, data) {
            if (data is Map && (data['putts'] ?? 0) > 0) {
              try {
                dates.add(
                  DateTime(int.parse(year), int.parse(month), int.parse(day)),
                );
              } catch (_) {}
            }
          });
        }
      });
    }
  });
  dates.sort();
  if (dates.isEmpty) return {'current': 0, 'record': 0};
  int current = 1;
  int maxStreak = 1;
  for (int i = 1; i < dates.length; i++) {
    if (isConsecutiveDay(dates[i - 1], dates[i])) {
      current += 1;
    } else if (dates[i] != dates[i - 1]) {
      current = 1;
    }
    if (current > maxStreak) maxStreak = current;
  }
  final today = DateTime.now();
  final lastDay = dates.last;
  // If last recorded day is not today or yesterday, current streak is zero
  final int diffToToday = lastDay
      .difference(DateTime(today.year, today.month, today.day))
      .inDays;
  if (!(diffToToday == 0 || diffToToday == -1)) {
    current = 0;
  }
  return {'current': current, 'record': maxStreak};
}

/// Returns the number of putts made on a specific day.
///
/// Parameters:
/// - [totalUserData]: Nested map containing user data.
/// - [year], [month], [day]: Strings representing the date to query.
///
/// Returns the putts count for the specified day, or 0 if no data exists.
int getDayPutts(Map totalUserData, String year, String month, String day) {
  if (totalUserData[year] != null) {
    if (totalUserData[year][month] != null) {
      if (totalUserData[year][month][day] != null) {
        return totalUserData[year][month][day]['putts'] ?? 0;
      }
    }
  }
  return 0;
}

/// Returns the total number of putts made in a specific month.
///
/// Parameters:
/// - [totalUserData]: Nested map containing user data.
/// - [year], [month]: Strings representing the month to query.
///
/// Returns the putts count for the specified month, or 0 if no data exists.
int getMonthPutts(Map totalUserData, String year, String month) {
  if (totalUserData[year] != null) {
    if (totalUserData[year][month] != null) {
      return totalUserData[year][month]['putts'] ?? 0;
    }
  }
  return 0;
}

/// Returns the personal best (pb) for 'jyly' stats in a specific month.
///
/// Parameters:
/// - [totalUserData]: Nested map containing user data.
/// - [year], [month]: Strings representing the month to query.
///
/// Returns the 'jyly' personal best value, or 0 if not available.
///
/// Note: 'jyly' appears to be a specific game or metric tracked separately.
int getJylyMonthPb(Map totalUserData, String year, String month) {
  if (totalUserData[year] != null) {
    if (totalUserData[year][month] != null) {
      if (totalUserData[year][month]['statsPerGame'] != null) {
        if (totalUserData[year][month]['statsPerGame']['jyly'] != null) {
          return totalUserData[year][month]['statsPerGame']['jyly']['pb'] ?? 0;
        }
      }
    }
  }
  return 0;
}

/// Retrieves the goal value for a specified goal type.
///
/// Parameters:
/// - [goals]: Map containing different goal types and their details.
/// - [type]: The goal type to query.
///
/// Returns the goal value for the given type, or 0 if not set.
int getGoal(Map goals, String type) {
  if (goals[type] != null) {
    return goals[type]['goal'] ?? 0;
  }
  return 0;
}

/// Checks if a goal type exists within the user's goals.
///
/// Parameters:
/// - [type]: The goal type to check.
/// - [goals]: Map containing user goals.
///
/// Returns true if the type exists, false otherwise.
bool typeExists(String type, Map goals) {
  return goals.keys.contains(type);
}
