import 'package:material_ui/material_ui.dart';
import 'package:dgputt/components/progress/putts_hits_card.dart';
import 'package:dgputt/components/progress/variant_stats_card.dart';
import 'package:dgputt/screens/progress/components/cornhole_opponent_card.dart';
import 'package:dgputt/services/data/hit_putt_data_filter.dart';
import 'package:dgputt/models/game.dart';
import 'package:dgputt/components/progress/variant_labels.dart';
import 'package:dgputt/components/progress/data_aggregation.dart';
import 'package:dgputt/components/progress/game_selector.dart';
import 'package:dgputt/components/progress/period_selector.dart';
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

    final String selectedGame = gamesProvider.selectedGame;
    final List<String> gamestrings = gamesProvider.variantSuffixes;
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
            ),
          ),
        ),
      ],
    );
  }

  @override
  bool get wantKeepAlive => true;
}
