import 'package:dgputt/models/custom_game.dart';
import 'package:dgputt/services/custom_game/custom_game_service.dart';
import 'package:flutter/foundation.dart';

/// The signed-in player's own practice games.
class CustomGamesProvider extends ChangeNotifier {
  CustomGamesProvider({CustomGameService? service})
    : _service = service ?? CustomGameService();

  final CustomGameService _service;

  String? _uid;
  List<CustomGame> _games = const [];
  bool _failed = false;

  List<CustomGame> get games => _games;

  /// The last load didn't get through, so [games] may be missing some.
  bool get failed => _failed;

  /// Loads [uid]'s games. Another player's games are cleared right away.
  Future<void> load(String uid) async {
    if (uid != _uid) {
      _uid = uid;
      _games = const [];
      notifyListeners();
    }
    try {
      final loaded = await _service.load(uid);
      if (uid != _uid) return;
      _games = loaded;
      _failed = false;
    } catch (error) {
      if (uid != _uid) return;
      debugPrint('Custom games not loaded: $error');
      _failed = true;
    }
    notifyListeners();
  }

  /// Whether another game than [except] is already called [name].
  bool nameTaken(String name, {String? except}) {
    final wanted = name.trim().toLowerCase();
    return _games.any(
      (g) => g.id != except && g.name.trim().toLowerCase() == wanted,
    );
  }

  Future<CustomGame> save(String uid, CustomGame game) async {
    final saved = await _service.save(uid, game);
    await load(uid);
    return saved;
  }

  Future<void> delete(String uid, CustomGame game) async {
    final id = game.id;
    if (id == null) return;
    await _service.delete(uid, id);
    await load(uid);
  }
}
