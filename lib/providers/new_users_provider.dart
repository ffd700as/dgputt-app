import 'package:flutter/material.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:intl/intl.dart';

class NewUsersProvider extends ChangeNotifier {
  List<Map<String, dynamic>> todaysNewUsers = [];
  List<Map<String, List<String>>> lastWeeksNewUsers = [{}];
  bool isLoading = true;

  final DatabaseReference dbRef = FirebaseDatabase.instance.ref().child(
    '_users',
  );

  NewUsersProvider() {
    loadData();
  }

  Future<void> loadData() async {
    isLoading = true;
    await fetchTodaysNewUsers();
    await fetchLastWeeksNewUsers();
    isLoading = false;
  }

  Future<void> fetchTodaysNewUsers() async {
    todaysNewUsers = await _fetchNewUsersForDate(DateTime.now());
    todaysNewUsers.sort((a, b) => b['created'].compareTo(a['created']));
    notifyListeners();
  }

  Future<void> fetchLastWeeksNewUsers() async {
    for (int i = 1; i < 15; i++) {
      DateTime date = DateTime.now().subtract(Duration(days: i));
      String formattedDate = DateFormat('yyyy-MM-dd').format(date);

      var dbEvent = await dbRef
          .orderByChild('created')
          .startAt('${formattedDate}T00:00:00')
          .endAt('${formattedDate}T23:59:59')
          .once();

      if (dbEvent.snapshot.value != null) {
        Map<dynamic, dynamic> usersData =
            dbEvent.snapshot.value as Map<dynamic, dynamic>;
        List<String> userIds = usersData.keys.cast<String>().toList();

        lastWeeksNewUsers[0][DateFormat(
              'dd.MMM',
            ).format(DateTime.parse(date.toIso8601String()))] =
            userIds;
      } else {
        // Handle the case where there are no users (e.g., set an empty list or perform some other action)
        lastWeeksNewUsers[0][DateFormat(
              'dd.MMM',
            ).format(DateTime.parse(date.toIso8601String()))] =
            <String>[];
      }
    }

    notifyListeners();
  }

  Future<List<Map<String, dynamic>>> _fetchNewUsersForDate(
    DateTime date,
  ) async {
    String startOfDay = DateTime(
      date.year,
      date.month,
      date.day,
    ).toIso8601String();
    String startOfNextDay = DateTime(
      date.year,
      date.month,
      date.day + 1,
    ).toIso8601String();

    DatabaseEvent dbEvent = await dbRef
        .orderByChild('created')
        .startAfter(startOfDay)
        .endBefore(startOfNextDay)
        .once();

    if (dbEvent.snapshot.value == null) {
      return [];
    }

    if (dbEvent.snapshot.value is! Map) {
      return [];
    }

    Map<dynamic, dynamic> usersFromDb =
        dbEvent.snapshot.value as Map<dynamic, dynamic>;
    List<Map<String, dynamic>> usersList = [];

    for (var entry in usersFromDb.entries) {
      final userData = Map<String, dynamic>.from(entry.value);
      usersList.add({
        'uid': entry.key,
        'displayName': userData['displayName'],
        // Older app versions still write e-mail here until a function moves it.
        'email': userData['email'],
        'created': userData['created'],
      });
    }

    // E-mail lives in /_usersPrivate, which only admins (and the user) can read.
    await Future.wait(
      usersList.map((user) async {
        final snap = await FirebaseDatabase.instance
            .ref('_usersPrivate/${user['uid']}/email')
            .get();
        if (snap.value is String) user['email'] = snap.value;
      }),
    );

    return usersList;
  }
}
