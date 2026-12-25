import 'package:dgputt/models/custom_game.dart';
import 'package:dgputt/models/custom_game_color.dart';
import 'package:dgputt/models/custom_game_icon.dart';

/// Field on a stored round that says which of the player's own games it was.
const String customGameField = 'customGame';

/// Field on a stored round, false when it stays out of the statistics. The
/// Cloud Functions read it too (functions/helpers/statsGameRules.js).
const String countInTotalsField = 'countInTotals';

/// Whether a stored [round] counts in the player's statistics.
bool countsInTotals(Map<Object?, Object?> round) =>
    round[countInTotalsField] != false;

/// What a round of [game] stores on top of an ordinary one.
Map<String, Object?> customGameRoundFields(CustomGame game) => {
  customGameField: {
    'id': game.id,
    'name': game.name,
    'icon': game.icon.name,
    'color': game.color.name,
  },
  if (!game.countInTotals) countInTotalsField: false,
};

/// Which of the player's own games a stored [round] was, or null when it was
/// another game.
///
/// Shows the game's name, icon and colour as they are now if it is among [games], and
/// as they were when the round was played if it has been deleted.
({String id, String name, CustomGameIcon icon, CustomGameColor color})?
customGameOfRound(Map<Object?, Object?> round, Iterable<CustomGame> games) {
  final stored = round[customGameField];
  if (stored is! Map) return null;
  final id = '${stored['id']}';
  for (final game in games) {
    if (game.id == id) {
      return (id: id, name: game.name, icon: game.icon, color: game.color);
    }
  }
  return (
    id: id,
    name: '${stored['name'] ?? ''}',
    icon: CustomGameIcon.fromName(stored['icon']),
    color: CustomGameColor.fromName(stored['color']),
  );
}
