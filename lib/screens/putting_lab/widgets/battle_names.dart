import 'package:dgputt/models/battle_entry.dart';
import 'package:dgputt/models/battle_record.dart';

/// The mold or nickname is enough, unless two of them share it.
List<String> entryNames(List<BattleEntry> entries) {
  final bool same =
      entries.map((BattleEntry e) => e.shortName).toSet().length <
      entries.length;
  return [for (final BattleEntry e in entries) same ? e.name : e.shortName];
}

/// Who won, like 'Luna is champion'.
String championsLine(BattleRecord battle, Map<String, BattleEntry> entries) {
  final List<String> names = entryNames([
    for (final String id in battle.champions) ?entries[id],
  ]);
  if (names.length == 1) return '${names.single} is champion';
  // More than three don't fit in a headline.
  if (names.length > 3) {
    return '${names.length} ${battle.parameter.plural} share the title';
  }
  return '${names.sublist(0, names.length - 1).join(', ')} and '
      '${names.last} share the title';
}
