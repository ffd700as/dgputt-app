import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/league_player_rating.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/providers/league/active_league/league_players_provider.dart';
import 'package:dgputt/screens/league/views/league/views/players/components/player_rating_tile.dart';
import 'package:dgputt/services/league/league_players_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The league's Players tab: everyone active this season, highest rating
/// first, with the number of rated matches behind each rating.
///
/// Who counts as active is set out on [LeaguePlayersService].
class Players extends StatelessWidget {
  const Players({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<LeaguePlayersProvider>(
      create: (_) => LeaguePlayersProvider(
        activeLeagueProvider: Provider.of<ActiveLeagueProvider>(
          context,
          listen: false,
        ),
      ),
      child: const _PlayersContent(),
    );
  }
}

class _PlayersContent extends StatelessWidget {
  const _PlayersContent();

  @override
  Widget build(BuildContext context) {
    // Watched so a refreshed league, or a newly chosen active season,
    // rebuilds the list. The provider skips the read when nothing changed.
    final LeagueInstance? league = context
        .watch<ActiveLeagueProvider>()
        .activeLeague;
    final LeaguePlayersProvider provider = context
        .watch<LeaguePlayersProvider>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted) provider.load();
    });

    if (league == null) return const SizedBox.shrink();

    if (provider.hasError) {
      return _Message(
        text: "Could not load this league's players.",
        action: AppButton.secondary(
          label: 'Try again',
          onPressed: () => provider.load(force: true),
        ),
      );
    }

    final List<LeaguePlayerRating> players = provider.players;
    if (provider.isLoading && players.isEmpty) {
      return const Center(child: CircularProgressIndicator.adaptive());
    }
    if (players.isEmpty) {
      return _Message(
        text: LeaguePlayersService.currentSeasonId(league) == null
            ? 'No players have joined an event in this league yet.'
            : 'No players have joined an event this season yet.',
      );
    }

    final String? seasonTitle = _seasonTitle(league);
    return RefreshIndicator.adaptive(
      onRefresh: () => provider.load(force: true),
      child: ListView.builder(
        padding: context.appDimensions.paddingPage,
        itemCount: players.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return _Header(seasonTitle: seasonTitle, count: players.length);
          }
          return PlayerRatingTile(player: players[index - 1]);
        },
      ),
    );
  }

  String? _seasonTitle(LeagueInstance league) {
    final String? id = LeaguePlayersService.currentSeasonId(league);
    if (id == null) return null;
    for (final LeagueSeason season in league.seasons ?? const []) {
      if (season.id == id && season.title.isNotEmpty) return season.title;
    }
    return null;
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.seasonTitle, required this.count});

  final String? seasonTitle;
  final int count;

  @override
  Widget build(BuildContext context) {
    final String scope = seasonTitle == null ? '' : ' in $seasonTitle';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppText.bodySmall(
          '$count ${count == 1 ? 'player' : 'players'} active$scope, '
          'ranked by rating.',
          color: context.appColors.textMuted,
        ),
        const VerticalGap.small(),
        const PlayerRatingHeaderRow(),
        const VerticalGap.tiny(),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.text, this.action});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: context.appDimensions.paddingPage,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppText.body(text, textAlign: TextAlign.center),
            if (action != null) ...[const VerticalGap.small(), action!],
          ],
        ),
      ),
    );
  }
}
