import 'package:dgputt/components/game_listtile.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/custom_game.dart';
import 'package:dgputt/models/game.dart';
import 'package:dgputt/models/station_variant.dart';
import 'package:dgputt/providers/custom_games_provider.dart';
import 'package:dgputt/screens/custom_game/edit_game_screen.dart';
import 'package:dgputt/screens/custom_game/play_game_screen.dart';
import 'package:dgputt/utils/show_subscribe_bodysheet.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The player's own games on the practice page, and the way to make one.
/// Needs a subscription: [locked] shows the games but opens the offer.
class MyGamesSection extends StatefulWidget {
  const MyGamesSection({
    super.key,
    required this.locked,
    required this.gridDelegate,
  });

  final bool locked;

  /// The practice page's grid, so the tiles match the ones above.
  final SliverGridDelegate gridDelegate;

  @override
  State<MyGamesSection> createState() => _MyGamesSectionState();
}

class _MyGamesSectionState extends State<MyGamesSection> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  void _load() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (mounted && uid != null) context.read<CustomGamesProvider>().load(uid);
  }

  void _create() {
    if (widget.locked) {
      showSubscribebodySheet(context);
      return;
    }
    Navigator.of(context).push<EditGameResult>(
      MaterialPageRoute(builder: (_) => const EditGameScreen()),
    );
    FirebaseAnalytics.instance.logScreenView(
      screenClass: 'Game',
      screenName: 'Create game',
    );
  }

  void _play(CustomGame game) {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => PlayGameScreen(game: game)));
    // Never the game's own name: players write those themselves.
    FirebaseAnalytics.instance.logScreenView(
      screenClass: 'Game',
      screenName: 'Custom game',
    );
  }

  Game _tile(CustomGame game) => Game(
    title: game.name,
    subtitle: '',
    dbString: StationVariant.gameKeyFor(game.config),
    short: '',
    description: const [],
    putters: '',
    icon: Icons.sports_golf,
    time: 0,
    game: const SizedBox.shrink(),
    free: false,
  );

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CustomGamesProvider>();
    final games = provider.games;
    final tiles = [for (final g in games) _tile(g)];
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText.heading2('My games'),
              const VerticalGap.small(),
              if (provider.failed) ...[
                AppText.bodySmall(
                  "Your games couldn't be loaded.",
                  color: context.appColors.textMuted,
                ),
                AppButton.text(label: 'Try again', onPressed: _load),
              ],
            ],
          ),
        ),
        SliverGrid.builder(
          gridDelegate: widget.gridDelegate,
          itemCount: games.length + 1,
          itemBuilder: (context, index) => index == games.length
              ? _CreateTile(locked: widget.locked, onTap: _create)
              : GameListTile(
                  games: tiles,
                  index: index,
                  locked: widget.locked,
                  press: () => _play(games[index]),
                ),
        ),
      ],
    );
  }
}

class _CreateTile extends StatelessWidget {
  const _CreateTile({required this.locked, required this.onTap});

  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final radius = BorderRadius.circular(context.appDimensions.radiusCard);
    return Card(
      elevation: 0,
      color: colors.background,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: colors.textMuted),
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(context.appSpacing.verticalSm),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  locked ? Icons.lock : Icons.add,
                  color: colors.textPrimary,
                  size: 30,
                ),
                const VerticalGap.tiny(),
                AppText.body('create game', fontWeight: FontWeight.bold),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
