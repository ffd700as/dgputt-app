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
import 'package:dgputt/screens/putt/components/shortcut_card.dart';
import 'package:dgputt/screens/putt/edit_practice_screen.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// How tiles are laid out on the practice page and when changing it.
class PracticeGrid {
  const PracticeGrid._();

  static const double gameAspectRatio = 2.2;
  static const double shortcutAspectRatio = 1.75;

  static SliverGridDelegate delegate(
    BuildContext context,
    double aspectRatio,
  ) => SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: 2,
    crossAxisSpacing: context.appSpacing.verticalSm,
    mainAxisSpacing: context.appSpacing.verticalSm,
    childAspectRatio: aspectRatio,
  );
}

/// The practice page: the player's shortcuts and games, as they have set it
/// up, and the way to everything else.
class PracticeHomeView extends StatefulWidget {
  const PracticeHomeView({
    super.key,
    required this.fullAccess,
    required this.onShortcut,
  });

  final bool fullAccess;
  final ValueChanged<HomeShortcut> onShortcut;

  @override
  State<PracticeHomeView> createState() => _PracticeHomeViewState();
}

class _PracticeHomeViewState extends State<PracticeHomeView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  void _load() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (!mounted || uid == null) return;
    context.read<CustomGamesProvider>().load(uid);
    context.read<PracticeHomeProvider>().load(uid);
  }

  void _edit() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => EditPracticeScreen(fullAccess: widget.fullAccess),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final fullAccess = widget.fullAccess;
    final home = context.watch<PracticeHomeProvider>().home;
    final own = context.watch<CustomGamesProvider>();
    final all = PracticeGame.all(
      builtIn: context.watch<HomeScreenProvider>().games,
      own: own.games,
      fullAccess: fullAccess,
    );
    final games = PracticeGame.on(home, all);
    final shown = {for (final g in games) g.id};
    // A free player keeps seeing what a subscription adds.
    final offered = [
      for (final g in all)
        if (g.locked && g.own == null && !shown.contains(g.id)) g,
    ];
    final left = all.length - games.length - offered.length;
    final shortcuts = [
      for (final s in home.shortcuts)
        if (fullAccess || !s.needsFullAccess) s,
    ];
    final padding = context.appDimensions.paddingPage;
    Widget padded(Widget sliver) => SliverPadding(
      padding: padding.copyWith(top: 0, bottom: context.appSpacing.verticalSm),
      sliver: sliver,
    );
    Widget box(Widget child) => padded(SliverToBoxAdapter(child: child));

    return CustomScrollView(
      slivers: [
        if (shortcuts.isNotEmpty)
          padded(
            SliverGrid.builder(
              gridDelegate: PracticeGrid.delegate(
                context,
                PracticeGrid.shortcutAspectRatio,
              ),
              itemCount: shortcuts.length,
              itemBuilder: (context, index) => ShortcutCard(
                shortcut: shortcuts[index],
                onTap: () => widget.onShortcut(shortcuts[index]),
              ),
            ),
          ),
        box(
          Row(
            children: [
              Expanded(child: AppText.heading2('My games')),
              AppButton.text(label: 'Edit', icon: Icons.edit, onPressed: _edit),
            ],
          ),
        ),
        if (own.failed)
          box(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText.bodySmall(
                  "Your own games couldn't be loaded.",
                  color: context.appColors.textMuted,
                ),
                AppButton.text(label: 'Try again', onPressed: _load),
              ],
            ),
          ),
        if (games.isEmpty && fullAccess)
          box(
            AppText.body(
              'No games here yet. Pick some from All games.',
              color: context.appColors.textMuted,
            ),
          ),
        padded(
          _grid(games, [
            if (!fullAccess)
              AddTile(
                label: 'create game',
                locked: true,
                onTap: () => createPracticeGame(context, locked: true),
              ),
          ]),
        ),
        if (offered.isNotEmpty) ...[
          box(AppText.heading2('More with full access')),
          padded(_grid(offered)),
        ],
        if (fullAccess || left > 0)
          box(
            _AllGamesRow(
              left: left,
              canCreate: fullAccess,
              onTap: () => showAllGamesSheet(context, fullAccess: fullAccess),
            ),
          ),
        const SliverToBoxAdapter(child: VerticalGap.medium()),
      ],
    );
  }

  Widget _grid(List<PracticeGame> games, [List<Widget> after = const []]) =>
      SliverGrid.list(
        gridDelegate: PracticeGrid.delegate(
          context,
          PracticeGrid.gameAspectRatio,
        ),
        children: [
          for (final game in games)
            GameListTile(
              games: [game.tile],
              index: 0,
              own: game.own != null,
              color: game.color(context),
              locked: game.locked,
              press: () => openPracticeGame(context, game),
            ),
          ...after,
        ],
      );
}

class _AllGamesRow extends StatelessWidget {
  const _AllGamesRow({
    required this.left,
    required this.canCreate,
    required this.onTap,
  });

  /// How many games are not on the page.
  final int left;
  final bool canCreate;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final radius = BorderRadius.circular(context.appDimensions.radiusCard);
    return Card(
      color: colors.surface,
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: radius),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: Icon(Icons.apps, color: colors.textMuted),
        title: AppText.body('All games', fontWeight: FontWeight.bold),
        subtitle: AppText.bodySmall(switch ((left, canCreate)) {
          (0, _) => 'Create your own',
          (_, true) => '$left more, or create your own',
          (_, false) => '$left more',
        }, color: colors.textMuted),
        trailing: Icon(Icons.chevron_right, color: colors.textMuted),
        onTap: onTap,
      ),
    );
  }
}
