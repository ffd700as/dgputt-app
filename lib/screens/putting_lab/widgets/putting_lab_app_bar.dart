import 'package:dgputt/components/games/game_description.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/models/game.dart';
import 'package:dgputt/providers/home_screen_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Looks like the app bar of a drill, without what only drills have (tags).
class PuttingLabAppBar extends StatelessWidget implements PreferredSizeWidget {
  const PuttingLabAppBar({
    super.key,
    required this.title,
    this.showInfo = false,
  });

  final String title;

  /// Shows the button that explains how a battle works.
  final bool showInfo;

  @override
  Size get preferredSize => const Size.fromHeight(69);

  @override
  Widget build(BuildContext context) {
    final Color color = context.gameColors.puttingLab;
    final int game = showInfo
        ? context.read<HomeScreenProvider>().games.indexWhere(
            (Game g) => g.dbString == 'puttinglab',
          )
        : -1;
    return AppBar(
      backgroundColor: color.withAlpha(20),
      leading: IconButton(
        icon: Icon(
          Icons.adaptive.arrow_back,
          color: context.appColors.textPrimary,
        ),
        tooltip: MaterialLocalizations.of(context).backButtonTooltip,
        onPressed: () => Navigator.maybePop(context),
      ),
      title: AppText.heading2(title, color: color),
      centerTitle: true,
      actions: [if (game >= 0) GameDescriptionSheet(index: game)],
    );
  }
}
