import 'dart:async';

import 'package:dgputt/models/practice_home.dart';
import 'package:dgputt/services/home_shortcut_service.dart';
import 'package:dgputt/services/practice_home_service.dart';
import 'package:flutter/foundation.dart';

/// The signed-in player's practice page, and what its shortcuts show.
class PracticeHomeProvider extends ChangeNotifier {
  PracticeHomeProvider({
    PracticeHomeService? service,
    HomeShortcutService? shortcutService,
  }) : _service = service ?? PracticeHomeService(),
       _shortcutService = shortcutService ?? HomeShortcutService();

  final PracticeHomeService _service;
  final HomeShortcutService _shortcutService;

  String? _uid;
  PracticeHome _home = const PracticeHome();
  final Map<HomeShortcut, ShortcutInfo?> _infos = {};

  PracticeHome get home => _home;

  /// Whether [shortcut] has been read, or has failed to be.
  bool isLoaded(HomeShortcut shortcut) => _infos.containsKey(shortcut);

  ShortcutInfo? infoOf(HomeShortcut shortcut) => _infos[shortcut];

  /// Loads [uid]'s page and what its shortcuts show. Another player's page is
  /// cleared right away.
  Future<void> load(String uid) async {
    if (uid != _uid) {
      _uid = uid;
      _home = const PracticeHome();
      _infos.clear();
      notifyListeners();
      _useIfNewer(uid, await _service.loadLocal(uid));
    }
    unawaited(refreshShortcuts());
    try {
      final remote = await _service.loadRemote(uid);
      if (uid != _uid) return;
      final shown = _home.shortcuts;
      if (_useIfNewer(uid, remote)) {
        await _service.saveLocal(uid, _home);
        if (!listEquals(shown, _home.shortcuts)) unawaited(refreshShortcuts());
      } else if ((_home.updatedAt ?? 0) > (remote?.updatedAt ?? 0)) {
        // Changed here while offline.
        _saveRemote(uid);
      }
    } catch (error) {
      debugPrint('Practice page not loaded: $error');
    }
  }

  bool _useIfNewer(String uid, PracticeHome? stored) {
    if (stored == null || uid != _uid) return false;
    if ((stored.updatedAt ?? 0) <= (_home.updatedAt ?? 0)) return false;
    _home = stored;
    notifyListeners();
    return true;
  }

  Future<void> refreshShortcuts() async {
    final uid = _uid;
    if (uid == null || _home.shortcuts.isEmpty) return;
    await _shortcutService.load(_home.shortcuts, uid, (shortcut, info) {
      if (uid != _uid) return;
      // What was read earlier says more than nothing.
      _infos[shortcut] = info ?? _infos[shortcut];
      notifyListeners();
    });
  }

  /// Shows [ids] on the page. With [save] off it is only for now, such as
  /// while a tile is being dragged.
  void setGames(List<String> ids, {bool save = true}) =>
      _change(_home.copyWith(games: ids), save);

  void setShortcuts(List<HomeShortcut> shortcuts, {bool save = true}) {
    _change(_home.copyWith(shortcuts: shortcuts), save);
    if (shortcuts.any((s) => !isLoaded(s))) unawaited(refreshShortcuts());
  }

  /// Puts a game just made on the page. Until the player has changed the page
  /// every game is on it anyway.
  void addNewGame(String id) {
    final games = _home.games;
    if (games != null && !games.contains(id)) setGames([...games, id]);
  }

  /// Takes a deleted game off the page.
  void removeGame(String id) {
    final games = _home.games;
    if (games != null && games.contains(id)) {
      setGames([
        for (final other in games)
          if (other != id) other,
      ]);
    }
  }

  void _change(PracticeHome home, bool save) {
    _home = home.copyWith(updatedAt: DateTime.now().millisecondsSinceEpoch);
    notifyListeners();
    if (save) saveChanges();
  }

  void saveChanges() {
    final uid = _uid;
    if (uid == null) return;
    unawaited(_service.saveLocal(uid, _home));
    _saveRemote(uid);
  }

  void _saveRemote(String uid) => unawaited(
    _service.saveRemote(uid, _home).catchError((Object error) {
      // It is on the phone, and is tried again at the next load.
      debugPrint('Practice page not saved: $error');
    }),
  );
}
