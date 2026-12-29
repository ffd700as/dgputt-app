import 'package:dgputt/models/battle_record.dart';
import 'package:dgputt/models/experiment.dart';
import 'package:dgputt/models/putter.dart';
import 'package:dgputt/services/putting_lab/putter_battle.dart';
import 'package:firebase_database/firebase_database.dart';

/// What a player has done in Putting Lab.
typedef LabContent = ({
  List<BattleRecord> battles,
  List<LabExperiment> experiments,
});

/// Reads and writes what Putting Lab stores.
///
/// - `_putterCatalog`: molds and plastics, the same for everyone.
/// - `_putters/{uid}`: the putters a player owns.
/// - `_puttLab/{uid}/battles`: the battles they have finished.
/// - `_puttLab/{uid}/experiments` and `sessions/{experimentId}`: what they are
///   testing, and the putts of each visit.
///
/// The last two are private to the player. A battle that counts in Progress is
/// also a round in `_dgputt2/{uid}`.
class PuttingLabService {
  PuttingLabService({required this.uid, DatabaseReference? root})
    : _root = root ?? FirebaseDatabase.instance.ref();

  final String uid;
  final DatabaseReference _root;

  DatabaseReference get _putters => _root.child('_putters').child(uid);
  DatabaseReference get _lab => _root.child('_puttLab').child(uid);
  DatabaseReference get _battles => _lab.child('battles');

  Future<PutterCatalog> fetchCatalog() async =>
      PutterCatalog.fromJson((await _root.child('_putterCatalog').get()).value);

  /// The player's putters, retired ones too, oldest first.
  Future<List<Putter>> fetchPutters(PutterCatalog catalog) async {
    final Object? node = (await _putters.get()).value;
    if (node is! Map) return [];
    return [
      for (final MapEntry<Object?, Object?> e in node.entries)
        if (e.value case final Map<Object?, Object?> json)
          Putter.fromJson('${e.key}', json, catalog),
    ]..sort((Putter a, Putter b) => a.createdAt.compareTo(b.createdAt));
  }

  /// Saves a new putter and returns its id.
  Future<String> addPutter({
    required String moldId,
    required String plasticId,
  }) async {
    final DatabaseReference ref = _putters.push();
    await ref.set({
      'mold': moldId,
      'plastic': plasticId,
      'createdAt': ServerValue.timestamp,
    });
    return ref.key!;
  }

  /// Brings a retired putter back, with everything it has done.
  Future<void> bringBack(String putterId) =>
      _putters.child(putterId).child('retiredAt').remove();

  /// A key to save a battle under. Saving again with the same key, after a
  /// lost connection, does not make a second battle.
  String newBattleKey() => _battles.push().key!;

  /// Only totals are stored: how many hits each putter had. A battle that
  /// counts in Progress is saved as a round too, in the same write, so there
  /// is never one without the other.
  Future<void> saveBattle(String key, PutterBattle battle) async {
    final Map<String, Object?> round = _progressRound(battle);
    try {
      await _root.update({
        '_puttLab/$uid/battles/$key': {
          'finishedAt': ServerValue.timestamp,
          'distanceIndex': battle.distanceIndex,
          'plannedRounds': battle.plannedRounds,
          'rounds': battle.rounds,
          if (battle.puttsEach > 1) 'puttsPerSet': battle.puttsEach,
          'putters': battle.hits,
          if (battle.names.isNotEmpty) ...{
            'parameter': battle.parameter.name,
            'names': battle.names,
          },
        },
        if (battle.countInProgress) ...{
          '_dgputt2/$uid/$key': round,
          '_dgputt2/_rounds/$key': {...round, 'user': uid},
        },
      });
    } catch (_) {
      // A round can't be written twice. When an earlier try went through
      // after all, this one is turned down and there is nothing left to save.
      if (!battle.countInProgress ||
          (await _battles.child(key).get()).value == null) {
        rethrow;
      }
    }
  }

  Map<String, Object?> _progressRound(PutterBattle battle) => _round(
    hits: {battle.distanceIndex: battle.totalHits},
    putts: {battle.distanceIndex: battle.totalPutts},
    at: DateTime.now(),
  );

  /// A round for the statistics, by distance. Others can read rounds, so it
  /// says nothing about what was tested.
  Map<String, Object?> _round({
    required Map<int, int> hits,
    required Map<int, int> putts,
    required DateTime at,
  }) {
    int total(Map<int, int> m) => m.values.fold(0, (int a, int b) => a + b);
    List<int> ladder(Map<int, int> m) => [
      for (int i = 0; i < 12; i++) m[i] ?? 0,
    ];
    return {
      'game': 'puttinglab',
      'score': total(hits),
      'putts': total(putts),
      'hits': total(hits),
      'puttsPerDst': ladder(putts),
      'hitsPerDst': ladder(hits),
      'dateTime': at.toIso8601String(),
      'dateTimeUtc': at.toUtc().toIso8601String(),
    };
  }

  /// Every finished battle, latest first, and every experiment, newest first.
  Future<LabContent> fetchLab() async {
    final Object? node = (await _lab.get()).value;
    Map<Object?, Object?> part(String name) =>
        node is Map && node[name] is Map ? node[name] as Map : const {};
    final Map<Object?, Object?> sessions = part('sessions');
    return (
      battles:
          [
            for (final MapEntry<Object?, Object?> e in part('battles').entries)
              ?BattleRecord.fromJson('${e.key}', e.value),
          ]..sort(
            (BattleRecord a, BattleRecord b) =>
                b.finishedAt.compareTo(a.finishedAt),
          ),
      experiments:
          [
            for (final MapEntry<Object?, Object?> e in part(
              'experiments',
            ).entries)
              ?LabExperiment.fromJson('${e.key}', e.value, sessions[e.key]),
          ]..sort(
            (LabExperiment a, LabExperiment b) =>
                b.createdAt.compareTo(a.createdAt),
          ),
    );
  }

  /// The tags the player has made for their drills, by category.
  Future<Map<String, List<String>>> fetchOwnTags() async {
    final Object? node =
        (await _root.child('_users').child(uid).child('tags').get()).value;
    final Map<String, List<String>> tags = {};
    final Iterable<Object?> all = switch (node) {
      final Map<Object?, Object?> map => map.values,
      final List<Object?> list => list,
      _ => const [],
    };
    for (final Object? tag in all) {
      if (tag
          case {'title': final String title, 'category': final String category}
          when title.trim().isNotEmpty) {
        // They are saved in lower case.
        final String name = title.trim();
        tags
            .putIfAbsent(category, () => [])
            .add(name[0].toUpperCase() + name.substring(1));
      }
    }
    return tags;
  }

  /// An id for a new experiment or session.
  String newKey() => _lab.push().key!;

  Future<void> saveExperiment(LabExperiment experiment) =>
      _lab.child('experiments').child(experiment.id).set(experiment.toJson());

  /// With all its sessions. Putts already counted in Progress stay there.
  Future<void> deleteExperiment(String id) =>
      _lab.update({'experiments/$id': null, 'sessions/$id': null});

  DatabaseReference _session(String experimentId, String id) =>
      _lab.child('sessions').child(experimentId).child(id);

  /// Saved after every set, so an interrupted session is not lost.
  Future<void> saveSession(String experimentId, LabSession session) {
    final DatabaseReference ref = _session(experimentId, session.id);
    return session.sets.isEmpty ? ref.remove() : ref.set(session.toJson());
  }

  /// Adds a finished session to the player's statistics, once.
  Future<void> countSession(String experimentId, LabSession session) async {
    final Map<int, int> hits = {};
    final Map<int, int> putts = {};
    for (final LabSet s in session.sets) {
      hits.update(
        s.distanceIndex,
        (int h) => h + s.hits,
        ifAbsent: () => s.hits,
      );
      putts.update(
        s.distanceIndex,
        (int p) => p + session.puttsPerSet,
        ifAbsent: () => session.puttsPerSet,
      );
    }
    final Map<String, Object?> round = _round(
      hits: hits,
      putts: putts,
      at: DateTime.fromMillisecondsSinceEpoch(session.finishedAt),
    );
    final String id = session.id;
    try {
      await _root.update({
        '_puttLab/$uid/sessions/$experimentId/$id/counted': true,
        '_dgputt2/$uid/$id': round,
        '_dgputt2/_rounds/$id': {...round, 'user': uid},
      });
    } catch (_) {
      // Turned down because an earlier try went through after all.
      final Object? saved =
          (await _root.child('_dgputt2').child(uid).child(id).get()).value;
      if (saved == null) rethrow;
      await _session(experimentId, id).child('counted').set(true);
    }
  }

  /// The id of the player's [moldId] in [plasticId]. They have one of each, so
  /// one that is already among [owned] is used again, and brought back when it
  /// was retired.
  Future<String> own(
    List<Putter> owned, {
    required String moldId,
    required String plasticId,
  }) async {
    for (final Putter p in owned) {
      if (p.moldId.toLowerCase() != moldId.toLowerCase() ||
          p.plasticId.toLowerCase() != plasticId.toLowerCase()) {
        continue;
      }
      if (p.retired) await bringBack(p.id);
      return p.id;
    }
    return addPutter(moldId: moldId, plasticId: plasticId);
  }

  /// No longer offered, but its results are kept.
  Future<void> retire(String putterId) =>
      _putters.child(putterId).child('retiredAt').set(ServerValue.timestamp);

  /// An empty nickname removes it.
  Future<void> setNickname(String putterId, String nickname) => _putters
      .child(putterId)
      .child('nickname')
      .set(nickname.isEmpty ? null : nickname);
}
