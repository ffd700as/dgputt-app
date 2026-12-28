import 'package:dgputt/models/putt_check.dart';
import 'package:firebase_database/firebase_database.dart';

/// Saved putt checks, at `_puttChecks/{uid}`. Only the player can read them.
class PuttCheckService {
  PuttCheckService(this._uid, {FirebaseDatabase? database})
    : _db = database ?? FirebaseDatabase.instance;

  final String _uid;
  final FirebaseDatabase _db;

  DatabaseReference get _ref => _db.ref('_puttChecks/$_uid');

  String newKey() => _ref.push().key!;

  /// Fails after a while without a connection. Safe to call again with the
  /// same [key].
  Future<void> save(String key, PuttCheckSession session) => _ref
      .child(key)
      .set(session.toJson())
      .timeout(const Duration(seconds: 15));

  /// The latest putt checks, newest first.
  Future<List<PuttCheckSession>> latest() async {
    final snapshot = await _ref.orderByChild('date').limitToLast(20).get();
    return [
      for (final child in snapshot.children)
        PuttCheckSession.fromJson(child.value as Map),
    ].reversed.toList();
  }
}
