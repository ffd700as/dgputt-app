import 'package:dgputt/models/battle_record.dart';
import 'package:dgputt/models/putter.dart';

/// The mold or nickname is enough, unless two of them share it.
List<String> putterNames(List<Putter> putters) {
  final bool same =
      putters.map((Putter p) => p.shortName).toSet().length < putters.length;
  return [for (final Putter p in putters) same ? p.name : p.shortName];
}

/// Who won, like 'Luna is champion'.
String championsLine(BattleRecord battle, Putter? Function(String id) putter) {
  final List<String> names = putterNames([
    for (final String id in battle.champions) ?putter(id),
  ]);
  if (names.length == 1) return '${names.single} is champion';
  // More than three don't fit in a headline.
  if (names.length > 3) return '${names.length} putters share the title';
  return '${names.sublist(0, names.length - 1).join(', ')} and '
      '${names.last} share the title';
}
