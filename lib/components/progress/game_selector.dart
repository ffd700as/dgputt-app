import 'package:material_ui/material_ui.dart';
import 'package:dgputt/models/game.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class GameSelector extends StatelessWidget {
  final String selectedGame;
  final List<GameType> games;
  final List<String?> dst;
  final ValueChanged<String?> onChanged;

  const GameSelector({
    super.key,
    required this.selectedGame,
    required this.games,
    required this.dst,
    required this.onChanged,
  });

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
        items: games.map((game) {
          return DropdownMenuItem<String>(
            value: game.key,
            child: Text(
              game.label,
              style: context.appText.body
                  .copyWith(fontWeight: FontWeight.bold)
                  .copyWith(color: context.gameColors.colorFor(game)),
            ),
          );
        }).toList(),
        onChanged: onChanged,
      ),
    );
  }
}
