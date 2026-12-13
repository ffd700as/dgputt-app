import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/league_player_rating.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/services/league/league_players_service.dart';
import 'package:flutter/foundation.dart';

/// State for the league's Players tab: the season's active players, ranked by
/// rating. Which players and how they rank is [LeaguePlayersService]'s call.
class LeaguePlayersProvider extends ChangeNotifier {
  LeaguePlayersProvider({
    required this.activeLeagueProvider,
    LeaguePlayersService? service,
  }) : _service = service ?? LeaguePlayersService();

  final ActiveLeagueProvider activeLeagueProvider;
  final LeaguePlayersService _service;

  List<LeaguePlayerRating> _players = const <LeaguePlayerRating>[];
  List<LeaguePlayerRating> get players => _players;

  bool isLoading = false;
  bool hasError = false;

  /// The league, season and event list the current list was built from.
  ///
  /// The tab asks again whenever the league provider changes, which includes
  /// the change this provider's own event load causes. Remembering what was
  /// already loaded keeps that from reading every rating twice.
  String? _loadedKey;
  List<LeagueEvent>? _loadedEvents;
  bool _disposed = false;

  /// Loads the list unless it is already built for the league as it stands.
  Future<void> load({bool force = false}) async {
    final LeagueInstance? league = activeLeagueProvider.activeLeague;
    if (league == null) return;
    final String key =
        '${league.id}|${LeaguePlayersService.currentSeasonId(league) ?? ''}';
    if (!force && key == _loadedKey) {
      // Already on its way, or already built from these very events.
      // Null counts too: events that could not be read are not retried on
      // every rebuild, only by a refresh or by Try again.
      if (isLoading || identical(league.events, _loadedEvents)) return;
    }

    _loadedKey = key;
    isLoading = true;
    hasError = false;
    _notify();

    try {
      final List<LeagueEvent> events = await activeLeagueProvider.fullEvents();
      // Set before the ratings are read: the event load above notifies, and
      // the tab's resulting call must see this list as already in hand.
      _loadedEvents = activeLeagueProvider.activeLeague?.events;
      final List<LeaguePlayerRating> ranked = await _service.fetchRankedPlayers(
        league,
        events,
      );
      if (key != _loadedKey) return;
      _players = ranked;
    } catch (error) {
      debugPrint('Could not load league players: $error');
      if (key != _loadedKey) return;
      hasError = true;
    }
    isLoading = false;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
