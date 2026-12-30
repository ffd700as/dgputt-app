import 'dart:async';

import 'package:dgputt/models/battle_entry.dart';
import 'package:dgputt/models/battle_record.dart';
import 'package:dgputt/models/experiment.dart';
import 'package:dgputt/models/putter.dart';
import 'package:dgputt/services/data/db_service.dart';
import 'package:dgputt/services/putting_lab/distance_advice.dart';
import 'package:dgputt/services/putting_lab/putting_lab_service.dart';
import 'package:dgputt/services/putting_lab/unfinished_battles.dart';
import 'package:flutter/foundation.dart';

/// The player's putters, battles and experiments.
class PuttingLabProvider extends ChangeNotifier {
  PuttingLabProvider({
    PuttingLabService Function()? createService,
    Future<Object?> Function()? fetchStats,
    this.timeout = const Duration(seconds: 10),
  }) : _createService =
           createService ?? (() => PuttingLabService(uid: DbService().uid)),
       _fetchStats =
           fetchStats ??
           (() async =>
               (await DbService().fetchTotalUserData()).snapshot.value);

  final PuttingLabService Function() _createService;

  /// The player's `_totalStats` node.
  final Future<Object?> Function() _fetchStats;

  /// Without a connection the database never answers.
  final Duration timeout;

  /// A session older than this was left without being finished.
  static const Duration _abandoned = Duration(hours: 1);

  PuttingLabService? _service;
  PutterCatalog _catalog = const PutterCatalog(molds: {}, plastics: {});
  List<Putter> _putters = const [];
  List<BattleRecord> _battles = const [];
  List<LabExperiment> _experiments = const [];
  List<UnfinishedBattle> _unfinished = const [];
  Map<String, List<String>> _ownTags = const {};
  bool _disposed = false;

  /// Counts the changes made here, so that a load can tell when what it has
  /// read is out of date.
  int _changes = 0;

  /// Changes made here that still wait for a connection. They are lost if the
  /// app is closed before that.
  int _waiting = 0;
  bool get isWaiting => _waiting > 0;

  bool loading = false;
  bool failed = false;

  /// Whether there is anything to show, possibly from an earlier load.
  bool loaded = false;

  PutterCatalog get catalog => _catalog;

  /// Retired ones too, oldest first.
  List<Putter> get allPutters => _putters;

  List<Putter> get putters => [
    for (final Putter p in _putters)
      if (!p.retired) p,
  ];

  /// Latest first.
  List<BattleRecord> get battles => _battles;

  /// Battles the player has left, latest first.
  List<UnfinishedBattle> get unfinishedBattles => _unfinished;

  /// Newest first.
  List<LabExperiment> get experiments => _experiments;

  Putter? putter(String? id) {
    for (final Putter p in _putters) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// Who takes part in a battle, by id. [names] are those of options that are
  /// not putters. A putter that is gone is left out.
  Map<String, BattleEntry> entries(
    Iterable<String> ids,
    Map<String, String> names,
  ) => {
    for (final String id in ids)
      id: ?(names.isEmpty ? putter(id) : NamedEntry(id, names[id] ?? id)),
  };

  LabExperiment? experiment(String id) {
    for (final LabExperiment e in _experiments) {
      if (e.id == id) return e;
    }
    return null;
  }

  /// Where the player should putt from, by their latest statistics.
  Future<DistanceAdvice> adviseDistance() =>
      DistanceAdvice.read(_fetchStats, timeout);

  Future<void> load() async {
    final PuttingLabService service = _createService();
    if (service.uid != _service?.uid) {
      // Someone else has signed in.
      loaded = false;
      _putters = const [];
      _battles = const [];
      _unfinished = const [];
      _experiments = const [];
      _ownTags = const {};
    }
    _service = service;
    final int changes = _changes;
    loading = true;
    failed = false;
    _notify();
    final Future<void> tags = _loadOwnTags(service);
    try {
      final (PutterCatalog catalog, LabContent lab) = await (
        service.fetchCatalog(),
        service.fetchLab(),
      ).wait.timeout(timeout);
      if (catalog.isEmpty) throw StateError('No putter catalog');
      final List<Putter> putters = await service
          .fetchPutters(catalog)
          .timeout(timeout);
      final List<UnfinishedBattle> unfinished = await _loadUnfinished(
        service.uid,
        lab.battles,
        putters,
      );
      if (!identical(service, _service)) return;
      _catalog = catalog;
      // Anything changed while this was read is newer here.
      if (!loaded || changes == _changes) {
        _unfinished = unfinished;
        _putters = putters;
        _battles = lab.battles;
        _experiments = lab.experiments;
      }
      loaded = true;
    } catch (e) {
      debugPrint('Putting Lab did not load: $e');
      if (!identical(service, _service)) return;
      failed = true;
    }
    loading = false;
    _notify();
    if (loaded) await _countAbandoned();
    await tags;
  }

  Future<List<UnfinishedBattle>> _loadUnfinished(
    String uid,
    List<BattleRecord> finished,
    List<Putter> putters,
  ) async {
    final UnfinishedBattles store = UnfinishedBattles(uid);
    final Set<String> done = {for (final BattleRecord b in finished) b.id};
    final Set<String> known = {for (final Putter p in putters) p.id};
    final List<UnfinishedBattle> all = [];
    for (final UnfinishedBattle b in await store.load()) {
      if (done.contains(b.id)) {
        // It was saved after all, without the answer coming through.
        await store.remove(b.id);
      } else if (b.battle.names.isNotEmpty ||
          known.containsAll(b.battle.putterIds)) {
        all.add(b);
      }
    }
    return all;
  }

  /// Keeps a battle under way, so that the player can leave it at any time.
  /// Before the first score there is nothing to keep.
  Future<void> keepBattle(String uid, UnfinishedBattle unfinished) async {
    if (!unfinished.battle.hasStarted) return dropBattle(uid, unfinished.id);
    if (uid == _service?.uid) {
      _unfinished = [
        unfinished,
        for (final UnfinishedBattle b in _unfinished)
          if (b.id != unfinished.id) b,
      ];
      _changed();
    }
    await UnfinishedBattles(uid).save(unfinished);
  }

  Future<void> dropBattle(String uid, String id) async {
    if (uid == _service?.uid) {
      _unfinished = [
        for (final UnfinishedBattle b in _unfinished)
          if (b.id != id) b,
      ];
      _changed();
    }
    await UnfinishedBattles(uid).remove(id);
  }

  /// Saves the result of a battle, which is then no longer under way. Can be
  /// called again after a failure, but not with more rounds.
  Future<void> finishBattle(
    PuttingLabService service,
    UnfinishedBattle unfinished,
  ) async {
    final String id = unfinished.id;
    unfinished.battle.end();
    // If the app is closed before the answer comes, it can only be saved again.
    await UnfinishedBattles(service.uid).save(unfinished);
    await service.saveBattle(id, unfinished.battle).timeout(timeout);
    if (service.uid == _service?.uid) {
      _battles = [
        unfinished.battle.toRecord(id),
        for (final BattleRecord b in _battles)
          if (b.id != id) b,
      ];
    }
    await dropBattle(service.uid, id);
  }

  /// Only adds choices, so nothing waits for it and a failure is no problem.
  Future<void> _loadOwnTags(PuttingLabService service) async {
    try {
      final Map<String, List<String>> tags = await service
          .fetchOwnTags()
          .timeout(timeout);
      if (!identical(service, _service)) return;
      _ownTags = tags;
      _notify();
    } catch (e) {
      debugPrint('Own tags did not load: $e');
    }
  }

  /// What a stance or style experiment can compare: the app's own first, then
  /// the player's tags of that kind.
  List<String> choicesFor(LabParameter parameter) {
    final List<String> choices = [...parameter.choices];
    if (choices.isEmpty) return choices;
    final Set<String> known = {for (final String c in choices) c.toLowerCase()};
    for (final String tag in _ownTags[parameter.name] ?? const <String>[]) {
      if (known.add(tag.toLowerCase())) choices.add(tag);
    }
    return choices;
  }

  /// Sessions the app was closed in the middle of.
  Future<void> _countAbandoned() async {
    final int before = DateTime.now()
        .subtract(_abandoned)
        .millisecondsSinceEpoch;
    for (final LabExperiment e in _experiments) {
      try {
        await _count(e, (LabSession s) => s.finishedAt < before);
      } catch (error) {
        debugPrint('Session not counted: $error');
      }
    }
  }

  /// Adds a putter, or brings back the one they already have: a player has one
  /// of each mold in a plastic.
  Future<String> addPutter(String moldId, String plasticId) async {
    for (final Putter p in _putters) {
      if (p.moldId.toLowerCase() != moldId.toLowerCase() ||
          p.plasticId.toLowerCase() != plasticId.toLowerCase()) {
        continue;
      }
      if (p.retired) await bringBack(p.id);
      return p.id;
    }
    final PuttingLabService service = _service!;
    final String id = service.newPutterKey();
    await _write(service.addPutter(id, moldId: moldId, plasticId: plasticId));
    _putters = [
      for (final Putter p in _putters)
        if (p.id != id) p,
      Putter.fromJson(id, {
        'mold': moldId,
        'plastic': plasticId,
        'createdAt': DateTime.now().millisecondsSinceEpoch,
      }, _catalog),
    ];
    _changed();
    return id;
  }

  Future<void> retire(String id) => _changePutter(
    id,
    _service!.retire(id),
    (Putter p) => p.copyWith(retired: true),
  );

  Future<void> bringBack(String id) => _changePutter(
    id,
    _service!.bringBack(id),
    (Putter p) => p.copyWith(retired: false),
  );

  Future<void> setNickname(String id, String nickname) {
    final String name = nickname.trim();
    return _changePutter(
      id,
      _service!.setNickname(id, name),
      (Putter p) => p.withNickname(name.isEmpty ? null : name),
    );
  }

  Future<void> _changePutter(
    String id,
    Future<void> write,
    Putter Function(Putter) change,
  ) async {
    await _write(write);
    _putters = [for (final Putter p in _putters) p.id == id ? change(p) : p];
    _changed();
  }

  /// Waits until [write] is saved. Without a connection it stays in line and
  /// goes through later, so after a while it counts as done here, and the
  /// player sees that it [isWaiting]. Throws when it was turned down.
  Future<void> _write(Future<void> write) async {
    try {
      await write.timeout(timeout);
    } on TimeoutException {
      _waiting++;
      _notify();
      unawaited(
        write
            .catchError((Object e) => debugPrint('Turned down later: $e'))
            .whenComplete(() {
              _waiting--;
              _notify();
            }),
      );
    }
  }

  PuttingLabService get service => _service!;

  String newKey() => _service!.newKey();

  /// Saves the setup of a new or changed experiment.
  Future<void> saveExperiment(LabExperiment experiment) async {
    await _write(_service!.saveExperiment(experiment));
    // Its sessions may have been saved or counted in the meantime.
    _put(
      experiment.copyWith(sessions: this.experiment(experiment.id)?.sessions),
    );
  }

  /// Its putts stay in Progress, so any not counted yet are counted first.
  Future<void> deleteExperiment(String id) async {
    final LabExperiment? e = experiment(id);
    if (e != null && e.countInProgress) {
      await _write(
        Future.wait([
          for (final LabSession s in e.sessions)
            if (!s.counted && s.sets.isNotEmpty) _service!.countSession(id, s),
        ]),
      );
    }
    await _write(_service!.deleteExperiment(id));
    _experiments = [
      for (final LabExperiment e in _experiments)
        if (e.id != id) e,
    ];
    _changed();
  }

  /// Keeps the session as it is now. Nothing waits for it to be saved: the
  /// player goes on putting, and [finishSession] makes sure in the end.
  void recordSession(String experimentId, LabSession session) {
    final LabExperiment? e = experiment(experimentId);
    if (e == null) return;
    _put(
      e.copyWith(
        sessions: [
          for (final LabSession s in e.sessions)
            if (s.id != session.id) s,
          if (session.sets.isNotEmpty) session,
        ],
      ),
    );
    _service!.saveSession(experimentId, session).catchError((Object error) {
      debugPrint('Session not saved yet: $error');
    });
  }

  /// Saves the last session for certain and counts it in Progress when the
  /// experiment does. Can be called again after a failure.
  Future<void> finishSession(String experimentId) async {
    final LabExperiment? e = experiment(experimentId);
    if (e == null || e.sessions.isEmpty) return;
    final LabSession last = e.sessions.last;
    if (last.counted) return;
    await _service!.saveSession(experimentId, last).timeout(timeout);
    await _count(e, (LabSession s) => s.id == last.id);
  }

  Future<void> _count(LabExperiment e, bool Function(LabSession) which) async {
    if (!e.countInProgress) return;
    for (final LabSession s in e.sessions) {
      if (s.counted || s.sets.isEmpty || !which(s)) continue;
      await _service!.countSession(e.id, s).timeout(timeout);
      final LabExperiment? now = experiment(e.id);
      if (now == null) return;
      _put(
        now.copyWith(
          sessions: [
            for (final LabSession o in now.sessions)
              o.id == s.id ? o.copyWith(counted: true) : o,
          ],
        ),
      );
    }
  }

  void _put(LabExperiment experiment) {
    final bool known = this.experiment(experiment.id) != null;
    _experiments = [
      if (!known) experiment,
      for (final LabExperiment e in _experiments)
        e.id == experiment.id ? experiment : e,
    ];
    _changed();
  }

  void _changed() {
    _changes++;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
