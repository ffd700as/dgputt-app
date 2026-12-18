import 'package:dgputt/components/games/exit_dialog.dart';
import 'package:dgputt/components/games/game_description.dart';
import 'package:dgputt/components/games/summary/summary_guide.dart';
import 'package:dgputt/components/games/tag_sheet.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/screens/home/home.dart';
import 'package:material_ui/material_ui.dart';

class GameAppBar extends StatelessWidget implements PreferredSizeWidget {
  final int? gameInit;
  final String? title;
  final Color? color;
  final int? gameIndex;
  final ValueChanged<List<String>?>? updateTags;
  final int? putts;
  final List<Widget> extraActions;

  /// Set once the round is over and its summary is on screen: the info button
  /// then explains that summary rather than how to play.
  final SummaryGuideKind? summaryGuide;

  const GameAppBar({
    super.key,
    this.gameInit,
    this.title,
    this.color,
    this.gameIndex,
    this.updateTags,
    this.putts,
    this.extraActions = const [],
    this.summaryGuide,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return AppBar(
      backgroundColor: gameIndex == 9
          ? Colors.transparent
          : color?.withAlpha(20),
      leading: IconButton(
        icon: Icon(Icons.adaptive.arrow_back, color: colors.textPrimary),
        onPressed: gameInit == 0 || putts == 0
            ? () {
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const Home(btmNavBarIndex: 2),
                  ),
                  (route) => false,
                );
              }
            : () => showExitDialog(context),
      ),
      title: AppText.heading2(
        title!,
        context: context,
        color: color ?? colors.textPrimary,
      ),
      centerTitle: true,
      actions: [
        Row(
          children: [
            ...extraActions,
            GameDescriptionSheet(
              index: gameIndex,
              summaryGuide: summaryGuide,
              gameColor: color,
            ),
            TagSheet(update: updateTags),
          ],
        ),
      ],
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(69);
}
