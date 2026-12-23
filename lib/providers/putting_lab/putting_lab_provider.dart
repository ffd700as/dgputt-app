import 'package:dgputt/models/battle_record.dart';
import 'package:dgputt/models/experiment.dart';
import 'package:dgputt/models/putter.dart';
import 'package:dgputt/services/data/db_service.dart';
import 'package:dgputt/services/putting_lab/distance_advice.dart';
import 'package:dgputt/services/putting_lab/putting_lab_service.dart';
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
  Map<String, List<String>> _ownTags = const {};
  bool _disposed = false;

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

  /// Newest first.
  List<LabExperiment> get experiments => _experiments;

  Putter? putter(String? id) {
    for (final Putter p in _putters) {
      if (p.id == id) return p;
    }
    return null;
  }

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
      _experiments = const [];
      _ownTags = const {};
    }
    _service = service;
    loading = true;
    failed = false;
    _notify();
    final Future<void> tags = _loadOwnTags(service);
    try {
      final (
        PutterCatalog catalog,
        ({List<BattleRecord> battles, List<LabExperiment> experiments}) lab,
      ) = await (
        service.fetchCatalog(),
        service.fetchLab(),
      ).wait.timeout(timeout);
      if (catalog.isEmpty) throw StateError('No putter catalog');
      final List<Putter> putters = await service
          .fetchPutters(catalog)
          .timeout(timeout);
      if (!identical(service, _service)) return;
      _catalog = catalog;
      _putters = putters;
      _battles = lab.battles;
      _experiments = lab.experiments;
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

  /// Adds a putter, or brings back the one they already have.
  Future<String> addPutter(String moldId, String plasticId) async {
    final String id = await _service!
        .own(_putters, moldId: moldId, plasticId: plasticId)
        .timeout(timeout);
    await _reloadPutters();
    return id;
  }

  Future<void> retire(String id) => _changePutter(_service!.retire(id));

  Future<void> bringBack(String id) => _changePutter(_service!.bringBack(id));

  Future<void> setNickname(String id, String nickname) =>
      _changePutter(_service!.setNickname(id, nickname.trim()));

  Future<void> _changePutter(Future<void> change) async {
    await change.timeout(timeout);
    await _reloadPutters();
  }

  Future<void> _reloadPutters() async {
    _putters = await _service!.fetchPutters(_catalog).timeout(timeout);
    _notify();
  }

  String newKey() => _service!.newKey();

  /// Saves the setup of a new or changed experiment.
  Future<void> saveExperiment(LabExperiment experiment) async {
    await _service!.saveExperiment(experiment).timeout(timeout);
    _put(experiment);
  }

  Future<void> deleteExperiment(String id) async {
    await _service!.deleteExperiment(id).timeout(timeout);
    _experiments = [
      for (final LabExperiment e in _experiments)
        if (e.id != id) e,
    ];
    _notify();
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
