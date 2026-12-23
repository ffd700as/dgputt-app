import 'package:dgputt/models/putter.dart';
import 'package:dgputt/providers/putting_lab/putting_lab_provider.dart';
import 'package:flutter/foundation.dart';

/// What the list for picking putters works on.
abstract interface class PutterPicker implements Listenable {
  PutterCatalog get catalog;

  /// The player's own, without retired ones.
  List<Putter> get putters;
  int get pickedCount;
  bool isSelected(String id);

  /// No more can be picked.
  bool get isFull;

  /// How many there can be, when that is worth saying.
  String? get note;

  void toggle(String id);

  /// Adds a putter to the player's own, and picks it.
  Future<String> addPutter(String moldId, String plasticId);
}

/// The two putters of an experiment. A third takes the place of the one picked
/// first, as two are picked from the start.
class PutterPairPicker extends ChangeNotifier implements PutterPicker {
  PutterPairPicker({required this.lab, required Iterable<String> picked})
    : _picked = [...picked];

  final PuttingLabProvider lab;
  final List<String> _picked;

  List<String> get picked => List.unmodifiable(_picked);

  @override
  PutterCatalog get catalog => lab.catalog;

  @override
  List<Putter> get putters => lab.putters;

  @override
  int get pickedCount => _picked.length;

  @override
  bool isSelected(String id) => _picked.contains(id);

  @override
  bool get isFull => false;

  @override
  String? get note => _picked.length < 2
      ? 'Pick two putters to compare.'
      : 'Pick another to replace the one you picked first.';

  @override
  void toggle(String id) {
    if (!_picked.remove(id)) _pick(id);
    notifyListeners();
  }

  @override
  Future<String> addPutter(String moldId, String plasticId) async {
    final String id = await lab.addPutter(moldId, plasticId);
    if (!_picked.contains(id)) _pick(id);
    notifyListeners();
    return id;
  }

  void _pick(String id) {
    if (_picked.length == 2) _picked.removeAt(0);
    _picked.add(id);
  }
}
