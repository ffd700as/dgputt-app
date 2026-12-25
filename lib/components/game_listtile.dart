import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/game.dart';
import 'package:dgputt/utils/show_subscribe_bodysheet.dart';
import 'package:material_ui/material_ui.dart';

class GameListTile extends StatelessWidget {
  final List<Game> games;
  final int index;
  final bool locked;
  final Function press;
  final VoidCallback? onLockedPress;

  /// Draws a highlight frame around the tile. Used where a tile is picked
  /// instead of opened, e.g. the format picker in the new match setup.
  final bool selected;

  /// Marks a game the player made.
  final bool own;

  /// Used instead of the colour of a built-in game.
  final Color? color;

  const GameListTile({
    required this.games,
    required this.index,
    required this.locked,
    super.key,
    required this.press,
    this.onLockedPress,
    this.selected = false,
    this.own = false,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final game = games[index];
    final colorBase =
        this.color ?? context.gameColors.colorForKey(game.dbString);
    final opacity = locked ? 0.2 : 1.0;
    final color = colorBase.withValues(alpha: opacity);
    final spacing = context.appSpacing;
    final radius = BorderRadius.circular(context.appDimensions.radiusCard);
    return Card(
      elevation: selected ? 3 : 1,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: selected
            ? BorderSide(color: context.appColors.ctaPrimary, width: 2)
            : BorderSide.none,
      ),
      color: context.appColors.surface,
      child: InkWell(
        borderRadius: radius,
        splashColor: colorBase,
        onTap: () {
          if (locked) {
            final handler = onLockedPress;
            if (handler != null) {
              handler();
            } else {
              showSubscribebodySheet(context);
            }
            return;
          }
          press();
        },
        child: Container(
          alignment: Alignment.center,
          padding: EdgeInsets.all(spacing.verticalSm),
          decoration: BoxDecoration(
            borderRadius: radius,
            color: colorBase.withValues(alpha: 0.05),
          ),
          child: Stack(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (locked)
                    Icon(Icons.lock, color: color, size: 16)
                  else if (own)
                    Icon(
                      Icons.person,
                      color: context.appColors.textMuted,
                      size: 16,
                      semanticLabel: 'Your game',
                    ),
                ],
              ),
              Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(game.icon, color: color, size: 30),
                      const VerticalGap.tiny(),
                      AppText.body(
                        game.title.toLowerCase(),
                        color: color,
                        fontWeight: FontWeight.bold,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
