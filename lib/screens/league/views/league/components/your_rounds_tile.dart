import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/screens/league/views/league/views/your_rounds/your_rounds.dart';
import 'package:dgputt/providers/league/active_league/your_rounds_provider.dart';

class YourRoundsTile extends StatelessWidget {
  final String user;

  /// Whether the user has a subscription.
  final bool hasAccess;
  final String? seasonFilter;
  final StatsFormatFilter? formatFilter;

  const YourRoundsTile({
    super.key,
    required this.user,
    required this.hasAccess,
    this.seasonFilter,
    this.formatFilter,
  });

  Widget _displayCardOrNothing(LeagueInstance? activeLeague) {
    if (activeLeague == null) return Container();
    // Always render the Stats view; the inner content will handle "no rounds" cases.
    return YourRounds(
      user: user,
      hasAccess: hasAccess,
      seasonFilter: seasonFilter,
      formatFilter: formatFilter,
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeLeagueProvider = Provider.of<ActiveLeagueProvider>(context);
    return _displayCardOrNothing(activeLeagueProvider.activeLeague);
  }
}
