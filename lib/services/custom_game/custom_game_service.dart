import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dgputt/models/custom_game.dart';
import 'package:dgputt/models/custom_game_color.dart';
import 'package:dgputt/models/custom_game_icon.dart';
import 'package:dgputt/services/league/stations/format_config_service.dart';
import 'package:flutter/foundation.dart';

/// Loads and saves the practice games players make.
///
/// They are stored in the same place as the player's station event formats
/// (`_leaguestations/users/{uid}/{id}`), which only the player can read and
/// write. [_practiceField] keeps the two apart: neither is listed with the
/// other.
class CustomGameService {
  CustomGameService({this._firestore});

  final FirebaseFirestore? _firestore;

  static const String _practiceField = practiceGameField;
  static const String _descriptionField = 'description';
  static const String _iconField = 'icon';
  static const String _colorField = 'color';
  static const String _totalsField = 'countInTotals';

  CollectionReference<Map<String, dynamic>> _games(String uid) =>
      (_firestore ?? FirebaseFirestore.instance)
          .collection('_leaguestations')
          .doc('users')
          .collection(uid);

  /// How [game] is stored.
  static Map<String, dynamic> toDoc(CustomGame game) => {
    ...formatConfigToFlatDoc(name: game.name, config: game.config),
    _practiceField: true,
    _descriptionField: game.description,
    _iconField: game.icon.name,
    _colorField: game.color.name,
    _totalsField: game.countInTotals,
  };

  static CustomGame fromDoc(String id, Map<String, dynamic> data) => CustomGame(
    id: id,
    config: formatConfigFromFlatDoc(data),
    description: data[_descriptionField] as String? ?? '',
    icon: CustomGameIcon.fromName(data[_iconField]),
    color: CustomGameColor.fromName(data[_colorField]),
    countInTotals: data[_totalsField] != false,
  );

  /// [uid]'s games by name.
  Future<List<CustomGame>> load(String uid) async {
    final snap = await _games(uid).where(_practiceField, isEqualTo: true).get();
    final games = <CustomGame>[
      for (final doc in snap.docs) fromDoc(doc.id, doc.data()),
    ];
    return games.where((g) => CustomGame.isPlayable(g.config)).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  /// Creates [game], or updates it when it has an id. Returns it as saved.
  Future<CustomGame> save(String uid, CustomGame game) async {
    final data = toDoc(game);
    final doc = _games(uid).doc(game.id);
    await sentOrQueued(doc.set(data, SetOptions(merge: true)));
    return game.copyWith(id: doc.id);
  }

  Future<void> delete(String uid, String id) =>
      sentOrQueued(_games(uid).doc(id).delete());

  /// Waits for [write], but not for ever: Firestore only completes one when
  /// the server answers. Without a connection it is already stored on the
  /// phone by then and is sent later, so it counts as done. A write the
  /// server refuses still fails.
  @visibleForTesting
  static Future<void> sentOrQueued(
    Future<void> write, {
    Duration patience = const Duration(seconds: 5),
  }) => write.timeout(patience, onTimeout: () {});
}
