import 'package:dgputt/utils/push_key.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';

class DbService {
  String get uid => FirebaseAuth.instance.currentUser!.uid;

  Future<DatabaseEvent> fetchTotalUserData({String? userId}) {
    return FirebaseDatabase.instance
        .ref('_totalStats')
        .child('user')
        .child(userId ?? uid)
        .once();
  }

  /// The player's nationality (`_users/{uid}/country`), or null when unset.
  Future<String?> fetchUserCountry() async {
    try {
      final snap = await FirebaseDatabase.instance
          .ref('_users')
          .child(uid)
          .child('country')
          .get();
      final value = snap.value;
      return value is String ? value : null;
    } catch (_) {
      return null;
    }
  }

  Future<DatabaseEvent> fetchTotalGameData(String game) {
    return FirebaseDatabase.instance
        .ref('_totalStats')
        .child('user')
        .child(uid)
        .child('statsPerGame')
        .child(game)
        .once();
  }

  Future<DatabaseEvent> fetchAimPutts({String? userId}) {
    return FirebaseDatabase.instance
        .ref('_aimPutts')
        .child(userId ?? uid)
        .once();
  }

  Future<DatabaseEvent> fetchAllRounds({String? userId}) {
    return FirebaseDatabase.instance
        .ref('_dgputt2')
        .child(userId ?? uid)
        .limitToLast(1)
        .once();
  }

  /// Every round the user has saved.
  Future<DataSnapshot> fetchUserRounds(String userId) =>
      FirebaseDatabase.instance.ref('_dgputt2').child(userId).get();

  /// The user's rounds stored as exactly [game], a name with its setup's id.
  Future<DataSnapshot> fetchUserRoundsOfGame(String userId, String game) =>
      FirebaseDatabase.instance
          .ref('_dgputt2')
          .child(userId)
          .orderByChild('game')
          .equalTo(game)
          .get();

  /// The rounds the user has saved since [since], and possibly a few older
  /// ones - callers filter on `dateTime`.
  ///
  /// Bounded by key rather than by `dateTime`, which has no index per user: a
  /// push key starts with the time it was made. The extra day covers a device
  /// clock that disagrees with the server's.
  Future<DataSnapshot> fetchUserRoundsSince(String userId, DateTime since) =>
      FirebaseDatabase.instance
          .ref('_dgputt2')
          .child(userId)
          .orderByKey()
          .startAt(pushKeyAt(since.subtract(const Duration(days: 1))))
          .get();

  Future<DatabaseEvent> fetchJylyList() {
    return FirebaseDatabase.instance
        .ref('_totalStats')
        .child('global')
        .child('statsPerGame')
        .child('jyly')
        .child('ratingList')
        .once();
  }

  Future<DatabaseEvent> fetchGlobalData() {
    return FirebaseDatabase.instance.ref('_totalStats').child('global').once();
  }

  Future<DatabaseEvent> fetchLastDaysRounds(String yesterday) {
    return FirebaseDatabase.instance
        .ref('_dgputt2/_rounds')
        .orderByChild('dateTime')
        .startAt(yesterday)
        .once();
  }

  Future<List<String>> fetchGameList() async {
    DatabaseEvent databaseEvent = await FirebaseDatabase.instance
        .ref('_totalStats')
        .child('user')
        .child(uid)
        .child('statsPerGame')
        .once();

    if (databaseEvent.snapshot.value is Map) {
      Map<dynamic, dynamic> values =
          databaseEvent.snapshot.value as Map<dynamic, dynamic>;
      return values.keys.cast<String>().toList();
    } else {
      return [];
    }
  }

  Future<void> experiment() async {
    DatabaseReference dbRef = FirebaseDatabase.instance.ref('_totalStats/user');

    // Fetch data once
    if (kDebugMode) {
      print('fetch started');
    }
    DatabaseEvent event = await dbRef.once();
    if (kDebugMode) {
      print('fetch finsihed');
    }

    // Access the snapshot
    DataSnapshot snapshot = event.snapshot;

    // Loop through all children (UIDs)
    Object? valueObj = snapshot.value;
    if (valueObj is Map<dynamic, dynamic>) {
      Map<dynamic, dynamic> values = valueObj;
      values.forEach((key, value) {
        // Check if 'goals' key exists
        if (value is Map && value.containsKey('goals')) {
          if (kDebugMode) {
            print("UID with goals: $key");
          }
        }
      });
    } else {
      if (kDebugMode) {
        print("Snapshot value is not a Map");
      }
    }
  }

  Future<Map<String, dynamic>> fetchUserProfile(String uid) async {
    final snap = await FirebaseDatabase.instance.ref('_users/$uid').get();
    if (snap.exists) {
      return {
        'displayName': snap.child('displayName').value,
        'pdgaNumber': snap.child('pdgaNumber').value,
        'aimPoint': snap.child('aimPoint').value,
      };
    }
    return {};
  }
}
