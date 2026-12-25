import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dgputt/models/custom_game.dart';
import 'package:dgputt/services/league/stations/format_config_service.dart';

/// Loads and saves the practice games players make.
///
/// They are kept with the player's own station formats
/// (`_leaguestations/users/{uid}/{id}`), which only the player can read and
/// write. [_practiceField] tells them apart from formats made for a league.
class CustomGameService {
  CustomGameService({this._firestore});

  final FirebaseFirestore? _firestore;

  static const String _practiceField = 'practiceGame';

  CollectionReference<Map<String, dynamic>> _games(String uid) =>
      (_firestore ?? FirebaseFirestore.instance)
          .collection('_leaguestations')
          .doc('users')
          .collection(uid);

  /// [uid]'s games by name.
  Future<List<CustomGame>> load(String uid) async {
    final snap = await _games(uid).where(_practiceField, isEqualTo: true).get();
    final games = <CustomGame>[
      for (final doc in snap.docs)
        CustomGame(id: doc.id, config: formatConfigFromFlatDoc(doc.data())),
    ];
    return games.where((g) => CustomGame.isPlayable(g.config)).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  /// Creates [game], or updates it when it has an id. Returns it as saved.
  Future<CustomGame> save(String uid, CustomGame game) async {
    final data = <String, dynamic>{
      ...formatConfigToFlatDoc(name: game.name, config: game.config),
      _practiceField: true,
    };
    final id = game.id;
    if (id == null) {
      final doc = await _games(uid).add(data);
      return CustomGame(id: doc.id, config: game.config);
    }
    await _games(uid).doc(id).set(data, SetOptions(merge: true));
    return game;
  }

  Future<void> delete(String uid, String id) => _games(uid).doc(id).delete();
}
