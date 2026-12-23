import 'dart:convert';

import 'package:dgputt/services/putting_lab/putter_battle.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A battle the player has left, to finish later. [id] is also what the
/// finished battle is saved under, so it can't be saved twice.
typedef UnfinishedBattle = ({String id, PutterBattle battle});

/// Keeps battles under way on this phone. They change with every tap, often
/// out where there is no connection, and only the result is worth storing.
class UnfinishedBattles {
  const UnfinishedBattles(this.uid);

  final String uid;

  String get _key => 'puttingLabBattles_$uid';

  /// Latest first.
  Future<List<UnfinishedBattle>> load() async {
    final Map<String, Object?> all = _read(
      await SharedPreferences.getInstance(),
    );
    return [
      for (final MapEntry<String, Object?> e in all.entries.toList().reversed)
        if (PutterBattle.fromJson(e.value) case final PutterBattle battle)
          (id: e.key, battle: battle),
    ];
  }

  Future<void> save(UnfinishedBattle unfinished) => _change(
    (Map<String, Object?> all) => all
      ..remove(unfinished.id)
      ..[unfinished.id] = unfinished.battle.toJson(),
  );

  Future<void> remove(String id) =>
      _change((Map<String, Object?> all) => all..remove(id));

  Future<void> _change(void Function(Map<String, Object?>) change) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    // Nothing is awaited from here, so quick changes can't undo each other.
    final Map<String, Object?> all = _read(prefs);
    change(all);
    await prefs.setString(_key, jsonEncode(all));
  }

  Map<String, Object?> _read(SharedPreferences prefs) {
    try {
      final Object? all = jsonDecode(prefs.getString(_key) ?? '{}');
      if (all is Map<String, Object?>) return all;
    } on FormatException catch (e) {
      debugPrint('Battles under way not readable: $e');
    }
    return {};
  }
}
