import 'package:dgputt/models/putter.dart';
import 'package:dgputt/services/putting_lab/putter_battle.dart';
import 'package:firebase_database/firebase_database.dart';

/// Reads and writes what Putting Lab stores.
///
/// - `_putterCatalog`: molds and plastics, the same for everyone.
/// - `_putters/{uid}`: the putters a player owns.
/// - `_puttLab/{uid}/battles`: the battles they have finished.
///
/// The last two are private to the player.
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

  /// Only totals are stored: how many hits each putter had.
  Future<void> saveBattle(String key, PutterBattle battle) =>
      _battles.child(key).set({
        'finishedAt': ServerValue.timestamp,
        'distanceIndex': battle.distanceIndex,
        'plannedRounds': battle.plannedRounds,
        'rounds': battle.rounds,
        'putters': battle.hits,
      });
}
