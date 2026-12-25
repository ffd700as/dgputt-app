import 'package:dgputt/components/full_width_toggle_buttons.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/custom_game.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/practice_home.dart';
import 'package:dgputt/providers/custom_games_provider.dart';
import 'package:dgputt/providers/home_screen_provider.dart';
import 'package:dgputt/providers/practice_home_provider.dart';
import 'package:dgputt/screens/compete/matches/widgets/match_setup_widgets.dart';
import 'package:dgputt/screens/custom_game/delete_game.dart';
import 'package:dgputt/screens/putt/components/practice_game_actions.dart';
import 'package:dgputt/utils/show_subscribe_bodysheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

enum PracticeSheetTab {
  games('Games'),
  shortcuts('Shortcuts');

  const PracticeSheetTab(this.label);

  final String label;
}

/// Every game and shortcut, to put on the practice page or take off it.
///
/// A tap on a game plays it, or with [editing] does the same as its button.
Future<void> showAllGamesSheet(
  BuildContext context, {
  required bool fullAccess,
  bool editing = false,
  PracticeSheetTab tab = PracticeSheetTab.games,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: context.appColors.background,
  builder: (_) => FractionallySizedBox(
    heightFactor: 0.9,
    child: _AllGamesSheet(
      page: context,
      fullAccess: fullAccess,
      editing: editing,
      initialTab: tab,
    ),
  ),
);

class _AllGamesSheet extends StatefulWidget {
  const _AllGamesSheet({
    required this.page,
    required this.fullAccess,
    required this.editing,
    required this.initialTab,
  });

  /// The page below, which games open from once the sheet is gone.
  final BuildContext page;
  final bool fullAccess;
  final bool editing;
  final PracticeSheetTab initialTab;

  @override
  State<_AllGamesSheet> createState() => _AllGamesSheetState();
}

class _AllGamesSheetState extends State<_AllGamesSheet> {
  late PracticeSheetTab _tab = widget.initialTab;

  /// The only win condition shown, or null for every game.
  RoundEnd? _winCondition;

  @override
  Widget build(BuildContext context) {
    final home = context.watch<PracticeHomeProvider>();
    return Padding(
      padding: context.appDimensions.paddingPage,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: AppText.heading2(
                  widget.editing ? 'Add to practice' : 'All games',
                ),
              ),
              IconButton(
                tooltip: 'Close',
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const VerticalGap.small(),
          FullWidthToggleButtons<PracticeSheetTab>(
            values: PracticeSheetTab.values,
            selected: _tab,
            labelOf: (tab) => tab.label,
            onChanged: (tab) => setState(() => _tab = tab),
          ),
          const VerticalGap.medium(),
          Expanded(
            child: switch (_tab) {
              PracticeSheetTab.games => _games(home),
              PracticeSheetTab.shortcuts => _shortcuts(home),
            },
          ),
        ],
      ),
    );
  }

  Widget _games(PracticeHomeProvider home) {
    final all = PracticeGame.all(
      builtIn: context.watch<HomeScreenProvider>().games,
      own: context.watch<CustomGamesProvider>().games,
      fullAccess: widget.fullAccess,
    );
    final onPage = PracticeGame.idsOn(home.home, all);
    // Own games first: they are what a player looks for here.
    final sorted = [
      ...all.where((g) => g.own != null),
      ...all.where((g) => g.own == null),
    ].where((g) => _winCondition == null || g.winCondition == _winCondition);
    void toggle(PracticeGame game) => home.setGames([
      for (final id in onPage)
        if (id != game.id) id,
      if (!onPage.contains(game.id)) game.id,
    ]);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppButton.primary(
          label: 'Create game',
          icon: widget.fullAccess ? Icons.add : Icons.lock,
          onPressed: () {
            final locked = !widget.fullAccess;
            if (widget.editing || locked) {
              createPracticeGame(context, locked: locked);
            } else {
              Navigator.of(context).pop();
              createPracticeGame(widget.page, locked: false);
            }
          },
        ),
        const VerticalGap.small(),
        _filter(),
        const VerticalGap.small(),
        Expanded(
          child: ListView(
            // A new list starts at the top.
            key: ValueKey(_winCondition),
            children: [
              if (sorted.isEmpty)
                AppText.body(
                  'No games with this win condition yet.',
                  color: context.appColors.textMuted,
                ),
              for (final game in sorted)
                _Entry(
                  icon: game.tile.icon,
                  color: context.gameColors.colorForKey(game.tile.dbString),
                  title: game.tile.title.toLowerCase(),
                  summary: game.summary,
                  added: onPage.contains(game.id),
                  locked: game.locked && !onPage.contains(game.id),
                  onToggle: () => toggle(game),
                  menu: switch (game.own) {
                    null => null,
                    final own => _OwnGameMenu(game: own, locked: game.locked),
                  },
                  onTap: widget.editing
                      ? null
                      : () {
                          Navigator.of(context).pop();
                          openPracticeGame(widget.page, game);
                        },
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _filter() => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      spacing: context.appSpacing.verticalXs,
      children: [
        for (final condition in <RoundEnd?>[null, ...RoundEnd.values])
          MatchChoiceChip(
            label: condition?.label ?? 'All',
            selected: _winCondition == condition,
            onTap: () => setState(() => _winCondition = condition),
          ),
      ],
    ),
  );

  Widget _shortcuts(PracticeHomeProvider home) {
    final chosen = home.home.shortcuts;
    final full = chosen.length >= PracticeHome.maxShortcuts;
    return ListView(
      children: [
        AppText.bodySmall(
          full
              ? 'You have four shortcuts. Remove one to add another.'
              : 'Cards at the top of the practice page. Up to four.',
          color: context.appColors.textMuted,
        ),
        const VerticalGap.small(),
        for (final shortcut in HomeShortcut.values)
          _Entry(
            icon: shortcut.icon,
            color: context.appColors.ctaPrimary,
            title: shortcut.label,
            summary: shortcut.description,
            added: chosen.contains(shortcut),
            locked: shortcut.needsFullAccess && !widget.fullAccess,
            onToggle: chosen.contains(shortcut)
                ? () => home.setShortcuts([
                    for (final s in chosen)
                      if (s != shortcut) s,
                  ])
                : full
                ? null
                : () => home.setShortcuts([...chosen, shortcut]),
          ),
      ],
    );
  }
}

enum _OwnGameAction { edit, delete }

/// What can be done with a game the player made. Deleting needs no
/// subscription.
class _OwnGameMenu extends StatelessWidget {
  const _OwnGameMenu({required this.game, required this.locked});

  final CustomGame game;
  final bool locked;

  @override
  Widget build(BuildContext context) => PopupMenuButton<_OwnGameAction>(
    tooltip: 'Edit or delete ${game.name}',
    icon: Icon(Icons.more_vert, color: context.appColors.textMuted),
    onSelected: (action) => switch (action) {
      _OwnGameAction.edit => editPracticeGame(context, game, locked: locked),
      _OwnGameAction.delete => deleteCustomGame(context, game),
    },
    itemBuilder: (_) => [
      PopupMenuItem(
        value: _OwnGameAction.edit,
        child: AppText.body('Edit game'),
      ),
      PopupMenuItem(
        value: _OwnGameAction.delete,
        child: AppText.body('Delete game', color: context.appColors.error),
      ),
    ],
  );
}

class _Entry extends StatelessWidget {
  const _Entry({
    required this.icon,
    required this.color,
    required this.title,
    required this.summary,
    required this.added,
    required this.locked,
    required this.onToggle,
    this.onTap,
    this.menu,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String summary;
  final bool added;
  final bool locked;

  /// Null when it can't be added now.
  final VoidCallback? onToggle;

  /// What a tap outside the button does, if not the same as the button.
  final VoidCallback? onTap;

  final Widget? menu;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final toggle = locked ? () => showSubscribebodySheet(context) : onToggle;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: color, size: 28),
      title: AppText.body(title, fontWeight: FontWeight.bold),
      subtitle: AppText.bodySmall(summary, color: colors.textMuted),
      onTap: onTap ?? toggle,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ?menu,
          IconButton(
            tooltip: locked
                ? 'Needs a subscription'
                : added
                ? 'Remove $title from practice'
                : 'Add $title to practice',
            onPressed: toggle,
            color: added ? colors.success : colors.ctaPrimary,
            icon: Icon(
              locked
                  ? Icons.lock
                  : added
                  ? Icons.check_circle
                  : Icons.add_circle,
            ),
          ),
        ],
      ),
    );
  }
}
