import 'package:dgputt/components/game_listtile.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/practice_home.dart';
import 'package:dgputt/providers/custom_games_provider.dart';
import 'package:dgputt/providers/home_screen_provider.dart';
import 'package:dgputt/providers/practice_home_provider.dart';
import 'package:dgputt/screens/putt/components/add_tile.dart';
import 'package:dgputt/screens/putt/components/all_games_sheet.dart';
import 'package:dgputt/screens/putt/components/practice_game_actions.dart';
import 'package:dgputt/screens/putt/components/practice_home_view.dart';
import 'package:dgputt/screens/putt/components/reorderable_tiles.dart';
import 'package:dgputt/screens/putt/components/shortcut_card.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Where the player chooses what is on the practice page. Every change is
/// kept as it is made.
class EditPracticeScreen extends StatelessWidget {
  const EditPracticeScreen({super.key, required this.fullAccess});

  final bool fullAccess;

  /// [list] with [moved] in the place of [target].
  static List<T> _move<T>(List<T> list, T moved, T target) {
    final to = list.indexOf(target);
    return [...list]
      ..remove(moved)
      ..insert(to, moved);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PracticeHomeProvider>();
    final all = PracticeGame.all(
      builtIn: context.watch<HomeScreenProvider>().games,
      own: context.watch<CustomGamesProvider>().games,
      fullAccess: fullAccess,
    );
    final ids = PracticeGame.idsOn(provider.home, all);
    final games = {
      for (final g in PracticeGame.on(provider.home, all)) g.id: g,
    };
    final chosen = provider.home.shortcuts;
    final shortcuts = {
      for (final s in chosen)
        if (fullAccess || !s.needsFullAccess) s.name: s,
    };

    return Scaffold(
      appBar: AppBar(
        backgroundColor: context.appColors.background,
        automaticallyImplyLeading: false,
        titleSpacing: context.appDimensions.paddingPage.left,
        title: AppText.heading2('Edit practice'),
        actions: [
          AppButton.primary(
            label: 'Done',
            size: AppButtonSize.compact,
            onPressed: () => Navigator.of(context).pop(),
          ),
          SizedBox(width: context.appDimensions.paddingPage.right),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: context.appDimensions.paddingPage.copyWith(top: 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText.bodySmall(
                'Hold and drag to change the order.',
                color: context.appColors.textMuted,
              ),
              const VerticalGap.medium(),
              AppText.heading2('Shortcuts'),
              const VerticalGap.small(),
              ReorderableTiles(
                aspectRatio: PracticeGrid.shortcutAspectRatio,
                ids: shortcuts.keys.toList(),
                nameOf: (id) => shortcuts[id]!.label,
                tileOf: (id) => ShortcutCard(shortcut: shortcuts[id]!),
                onMove: (moved, target) => provider.setShortcuts(
                  _move(chosen, shortcuts[moved]!, shortcuts[target]!),
                  save: false,
                ),
                onMoved: provider.saveChanges,
                onRemove: (id) => provider.setShortcuts([
                  for (final s in chosen)
                    if (s.name != id) s,
                ]),
                last: chosen.length < PracticeHome.maxShortcuts
                    ? AddTile(
                        label: 'add shortcut',
                        onTap: () => _add(context, PracticeSheetTab.shortcuts),
                      )
                    : null,
              ),
              const VerticalGap.large(),
              AppText.heading2('My games'),
              const VerticalGap.small(),
              ReorderableTiles(
                aspectRatio: PracticeGrid.gameAspectRatio,
                ids: games.keys.toList(),
                nameOf: (id) => games[id]!.tile.title,
                tileOf: (id) => IgnorePointer(
                  child: GameListTile(
                    games: [games[id]!.tile],
                    color: games[id]!.color(context),
                    index: 0,
                    locked: false,
                    press: () {},
                  ),
                ),
                onMove: (moved, target) =>
                    provider.setGames(_move(ids, moved, target), save: false),
                onMoved: provider.saveChanges,
                onEdit: (id) => switch (games[id]!.own) {
                  null => null,
                  final own => () => editPracticeGame(
                    context,
                    own,
                    locked: games[id]!.locked,
                  ),
                },
                onRemove: (id) => provider.setGames([
                  for (final other in ids)
                    if (other != id) other,
                ]),
                last: AddTile(
                  label: 'add game',
                  onTap: () => _add(context, PracticeSheetTab.games),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _add(BuildContext context, PracticeSheetTab tab) => showAllGamesSheet(
    context,
    fullAccess: fullAccess,
    editing: true,
    tab: tab,
  );
}
