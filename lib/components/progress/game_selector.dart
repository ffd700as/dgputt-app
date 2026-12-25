import 'package:material_ui/material_ui.dart';
import 'package:dgputt/models/custom_game.dart';
import 'package:dgputt/models/game.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class GameSelector extends StatelessWidget {
  final String selectedGame;
  final List<GameType> games;

  /// The player's own games, listed after [games].
  final List<CustomGame> ownGames;
  final List<String?> dst;
  final ValueChanged<String?> onChanged;

  const GameSelector({
    super.key,
    required this.selectedGame,
    required this.games,
    this.ownGames = const [],
    required this.dst,
    required this.onChanged,
  });

  /// The value an own game is selected by.
  static String ownGameValue(CustomGame game) => 'own:${game.id}';

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.appColors.surface,
        borderRadius: BorderRadius.circular(8),
      ),
      child: DropdownButton<String>(
        padding: const EdgeInsets.symmetric(horizontal: 8.0),
        underline: const SizedBox.shrink(),
        dropdownColor: context.appColors.surface,
        borderRadius: BorderRadius.circular(8),
        value: selectedGame,
        isExpanded: true,
        items: [
          for (final game in games)
            DropdownMenuItem<String>(
              value: game.key,
              child: Text(
                game.label,
                style: context.appText.body
                    .copyWith(fontWeight: FontWeight.bold)
                    .copyWith(color: context.gameColors.colorFor(game)),
              ),
            ),
          for (final game in ownGames)
            DropdownMenuItem<String>(
              value: ownGameValue(game),
              child: AppText.body(
                game.name,
                fontWeight: FontWeight.bold,
                color: context.appColors.ctaPrimary,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: onChanged,
      ),
    );
  }
}
