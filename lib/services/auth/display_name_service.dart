import 'package:firebase_database/firebase_database.dart';

/// Unique display names, kept in `/_displayNames/{key}: uid`.
///
/// Looking a name up reads one small node instead of every user, and the
/// database rules only let a user claim a free name (or keep their own), so
/// two people cannot end up with the same name even when they register at the
/// same time.
///
/// Older app versions write names straight to `/_users`. The
/// `syncDisplayNameClaim` Cloud Function claims those names for them.
class DisplayNameService {
  DisplayNameService({FirebaseDatabase? database})
    : _db = database ?? FirebaseDatabase.instance;

  final FirebaseDatabase _db;

  static const String _characters = '%.#\$[]/';

  /// The key for [name] in `/_displayNames`, or null for an empty name.
  ///
  /// Names compare case-insensitively and without surrounding whitespace.
  /// Characters the database does not allow in keys (and `%`) are written as
  /// `%XX`. Must match `displayNameKey` in functions/helpers/displayNameKey.js
  /// and scripts/migrate_user_privacy.py.
  static String? keyFor(String? name) {
    if (name == null) return null;
    final String normalized = name.trim().toLowerCase();
    if (normalized.isEmpty) return null;
    final StringBuffer key = StringBuffer();
    for (final int rune in normalized.runes) {
      final bool encode =
          rune <= 0x1f || rune == 0x7f || _characters.runes.contains(rune);
      if (encode) {
        key.write('%${rune.toRadixString(16).toUpperCase().padLeft(2, '0')}');
      } else {
        key.writeCharCode(rune);
      }
    }
    return key.toString();
  }

  /// True when [name] is free, or already belongs to [uid].
  Future<bool> isAvailable(String name, {String? uid}) async {
    final String? key = keyFor(name);
    if (key == null) return false;
    final DataSnapshot snap = await _db.ref('_displayNames/$key').get();
    return !snap.exists || (uid != null && snap.value == uid);
  }

  /// Root-update entries that claim [newName] for [uid] and release
  /// [oldName] if [uid] owns it.
  ///
  /// Meant to go in the same `update()` as the profile change, so the claim
  /// and the name land together or not at all. If someone else holds
  /// [newName] the whole update is denied (`permission-denied`).
  Future<Map<String, Object?>> claimPatch({
    required String uid,
    required String newName,
    String? oldName,
  }) async {
    final String? newKey = keyFor(newName);
    if (newKey == null) {
      throw ArgumentError.value(newName, 'newName', 'must not be empty');
    }
    final Map<String, Object?> patch = <String, Object?>{
      '_displayNames/$newKey': uid,
    };
    final String? oldKey = keyFor(oldName);
    if (oldKey != null && oldKey != newKey) {
      final DataSnapshot snap = await _db.ref('_displayNames/$oldKey').get();
      if (snap.value == uid) patch['_displayNames/$oldKey'] = null;
    }
    return patch;
  }
}
