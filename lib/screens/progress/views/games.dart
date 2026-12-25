import 'package:material_ui/material_ui.dart';
import 'package:dgputt/components/progress/putts_hits_card.dart';
import 'package:dgputt/components/progress/variant_stats_card.dart';
import 'package:dgputt/screens/progress/components/cornhole_opponent_card.dart';
import 'package:dgputt/screens/progress/components/own_game_progress.dart';
import 'package:dgputt/services/data/hit_putt_data_filter.dart';
import 'package:dgputt/models/custom_game.dart';
import 'package:dgputt/models/game.dart';
import 'package:dgputt/providers/custom_games_provider.dart';
import 'package:dgputt/components/progress/variant_labels.dart';
import 'package:dgputt/components/progress/data_aggregation.dart';
import 'package:dgputt/components/progress/game_selector.dart';
import 'package:dgputt/components/progress/period_selector.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/providers/progress_games_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/providers/progress_provider.dart';
import 'package:dgputt/components/progress/jyly_rating_card.dart';
import 'package:dgputt/components/progress/jyly_global_table.dart';
import 'package:dgputt/components/progress/aim_stats_card.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class Games extends StatefulWidget {
  const Games({super.key});

  @override
  GamesState createState() => GamesState();
}

class GamesState extends State<Games> with AutomaticKeepAliveClientMixin {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null) context.read<CustomGamesProvider>().load(uid);
      final gamesProvider = Provider.of<ProgressGamesProvider>(
        context,
        listen: false,
      );
      final settingsProvider = Provider.of<SettingsProvider>(
        context,
        listen: false,
      );
      final progressProvider = Provider.of<ProgressProvider>(
        context,
        listen: false,
      );
      final dst = settingsProvider.dst;
      final String game = gamesProvider.selectedGame;
      final variantLabels = getVariantLabels(game, dst).keys.toList();
      gamesProvider.setGame(game, variantLabels);
      if (game == 'aim') progressProvider.fetchAimPuttsIfNeeded();
    });
  }

  static const List<Map<String, String>> _periods = [
    {'value': 'all', 'label': 'All Time'},
    {'value': '12m', 'label': 'Last 12 Months'},
  ];

  static const List<GameType> _games = GameType.values;

  /// First day counted in [period], or null for all time. Twelve months are
  /// this one and the eleven before it.
  static DateTime? _periodStart(String period) {
    if (period != '12m') return null;
    final now = DateTime.now();
    return DateTime(now.year, now.month - 11);
  }

  // Removed initState and the state fields as per instructions

  // This method is used to build the data for the graph or table
  @override
  Widget build(BuildContext context) {
    super.build(context);
    final gamesProvider = Provider.of<ProgressGamesProvider>(context);
    final settingsProvider = Provider.of<SettingsProvider>(context);
    final progressProvider = Provider.of<ProgressProvider>(context);
    final dst = settingsProvider.dst;
    final totalUserData = progressProvider.totalUserData;

    if (totalUserData == null || totalUserData.isEmpty) {
      return const Center(child: CircularProgressIndicator.adaptive());
    }

    final ownGames = context.watch<CustomGamesProvider>().games;
    CustomGame? ownGame;
    for (final g in ownGames) {
      if (GameSelector.ownGameValue(g) == gamesProvider.selectedGame) {
        ownGame = g;
      }
    }
    // An own game that has been deleted can still be the selected one.
    final bool known =
        ownGame != null ||
        _games.any((g) => g.key == gamesProvider.selectedGame);
    final String selectedGame = known
        ? gamesProvider.selectedGame
        : GameType.stormputt.key;
    final List<String> gamestrings = known
        ? gamesProvider.variantSuffixes
        : getVariantLabels(selectedGame, dst).keys.toList();
    final String selectedPeriod = gamesProvider.selectedPeriod;
    if (selectedGame == 'aim' &&
        !progressProvider.aimPuttsLoaded &&
        !progressProvider.aimPuttsLoading) {
      final provider = progressProvider;
      Future.microtask(() {
        if (!mounted) return;
        provider.fetchAimPuttsIfNeeded();
      });
    }

    final jylyStats = totalUserData['advancedGameStats']?['jyly'];
    final int? liveRating = jylyStats?['liveRating'] as int?;
    final int? previousLiveRating = jylyStats?['previousLiveRating'] as int?;
    dynamic roundsRaw = jylyStats?['rounds'];
    List<dynamic> userRounds;
    if (roundsRaw is List) {
      userRounds = roundsRaw;
    } else if (roundsRaw is Map) {
      userRounds = roundsRaw.values.toList();
    } else {
      userRounds = [];
    }

    List<String> variantList;
    variantList = gamestrings.isEmpty ? [''] : gamestrings;
    // Build primary and comparison datasets
    final data = HitPuttDataService.buildHitPuttData(
      selectedGame: selectedGame,
      variantSuffixes: variantList,
      dst: dst,
      totalUserData: totalUserData,
      period: selectedPeriod,
    );
    final compareData = HitPuttDataService.buildHitPuttData(
      selectedGame: "All",
      variantSuffixes: const [''],
      dst: dst,
      totalUserData: totalUserData,
      period: selectedPeriod,
    );
    final color = context.gameColors.colorForKey(selectedGame);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(8.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: GameSelector(
                      selectedGame: selectedGame,
                      games: _games,
                      ownGames: ownGames,
                      dst: dst,
                      onChanged: (value) {
                        if (value != null) {
                          gamesProvider.setGame(
                            value,
                            getVariantLabels(value, dst).keys.toList(),
                          );
                          if (value == 'aim') {
                            progressProvider.fetchAimPuttsIfNeeded();
                          }
                        }
                      },
                    ),
                  ),
                  const HorizontalGap.small(),
                  PeriodSelector(
                    selectedPeriod: selectedPeriod,
                    periods: _periods,
                    onChanged: gamesProvider.setPeriod,
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              children: [
                if (ownGame != null)
                  OwnGameProgress(
                    key: ValueKey(ownGame.id),
                    game: ownGame,
                    dst: dst,
                    compareData: compareData,
                    since: _periodStart(selectedPeriod),
                    refreshedWith: totalUserData,
                  )
                else ...[
                  if (selectedGame == 'jyly') ...[
                    JylyRatingCard(
                      userRounds: userRounds,
                      liveRating: liveRating,
                      previousLiveRating: previousLiveRating,
                      // userRounds: userRounds,
                      color: color,
                    ),
                    GlobalJylyTable(
                      userProfiles: progressProvider.userProfiles,
                      jylyList: progressProvider.jylyList,
                      color: color,
                    ),
                  ],
                  PuttsHitsCard(
                    data: data,
                    compareData: compareData,
                    color: color,
                  ),
                  const VerticalGap.small(),
                  if (selectedGame == 'cornhole')
                    CornholeOpponentCard(
                      dst: dst,
                      color: color,
                      totalUserData: totalUserData,
                      selectedPeriod: selectedPeriod,
                    )
                  else if (selectedGame == 'aim')
                    AimStatsCard(
                      aimPutts: progressProvider.aimPutts ?? [],
                      selectedPeriod: selectedPeriod,
                      color: color,
                    )
                  else if (selectedGame != 'sevens')
                    VariantStatsCard(
                      statsList: computeVariantStats(
                        totalUserData: totalUserData,
                        selectedGame: selectedGame,
                        variantSuffixes: gamestrings,
                        selectedPeriod: selectedPeriod,
                      ),
                      selectedGame: selectedGame,
                      dst: dst,
                      color: color,
                    ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  bool get wantKeepAlive => true;
}
