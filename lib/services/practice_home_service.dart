import 'dart:convert';

import 'package:dgputt/models/practice_home.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Keeps the player's practice page: on their account, so it follows them to
/// another phone, and on this phone, so it is there before the network is.
class PracticeHomeService {
  PracticeHomeService({this._db});

  final DatabaseReference? _db;

  static String prefsKey(String uid) => 'practiceHome:$uid';

  DatabaseReference _ref(String uid) => (_db ?? FirebaseDatabase.instance.ref())
      .child('_usersPrivate/$uid/practiceHome');

  Future<PracticeHome?> loadLocal(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(prefsKey(uid));
    if (stored == null) return null;
    try {
      return PracticeHome.fromJson(jsonDecode(stored) as Map);
    } catch (_) {
      return null;
    }
  }

  Future<PracticeHome?> loadRemote(String uid) async {
    final value = (await _ref(uid).get()).value;
    return value is Map ? PracticeHome.fromJson(value) : null;
  }

  Future<void> saveLocal(String uid, PracticeHome home) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(prefsKey(uid), jsonEncode(home.toJson()));
  }

  /// Doesn't complete until the server has it, so not while offline.
  Future<void> saveRemote(String uid, PracticeHome home) =>
      _ref(uid).set(home.toJson());
}
