import 'package:dgputt/models/putter.dart';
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
