import 'package:dgputt/models/putter.dart';
import 'package:dgputt/services/putting_lab/putter_battle.dart';
import 'package:firebase_database/firebase_database.dart';

/// Reads and writes what Putting Lab stores.
///
/// - `_putterCatalog`: molds and plastics, the same for everyone.
/// - `_putters/{uid}`: the putters a player owns.
/// - `_puttLab/{uid}/battles`: the battles they have finished.
///
/// The last two are private to the player. A battle that counts in Progress is
/// also a round in `_dgputt2/{uid}`.
class PuttingLabService {
  PuttingLabService({required this.uid, DatabaseReference? root})
    : _root = root ?? FirebaseDatabase.instance.ref();

  final String uid;
  final DatabaseReference _root;

  DatabaseReference get _putters => _root.child('_putters').child(uid);
  DatabaseReference get _battles =>
      _root.child('_puttLab').child(uid).child('battles');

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
          'putters': battle.hits,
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

  /// The battle as a round for the statistics. Others can read rounds, so it
  /// has nothing about the putters.
  Map<String, Object?> _progressRound(PutterBattle battle) {
    final int putts = battle.rounds * battle.putterCount;
    final int hits = battle.hits.values.fold(0, (int a, int b) => a + b);
    List<int> atDistance(int count) => [
      for (int i = 0; i < 12; i++) i == battle.distanceIndex ? count : 0,
    ];
    final DateTime now = DateTime.now();
    return {
      'game': 'puttinglab',
      'score': hits,
      'putts': putts,
      'hits': hits,
      'puttsPerDst': atDistance(putts),
      'hitsPerDst': atDistance(hits),
      'dateTime': now.toIso8601String(),
      'dateTimeUtc': now.toUtc().toIso8601String(),
    };
  }
}
