import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/providers/league/leagues_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/league/views/leagues/components/league_row.dart';
import 'package:dgputt/services/league/league_activity_service.dart';
import 'package:dgputt/utils/distance_format.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

/// The leagues actually running right now, nearest first.
///
/// Sits above the full list on the search page, because a player looking for
/// a league to join wants the ones playing near them, not the alphabetically
/// first of three hundred.
class ActiveLeagues extends StatelessWidget {
  const ActiveLeagues({super.key});

  @override
  Widget build(BuildContext context) {
    final dimensions = context.appDimensions;
    final colors = context.appColors;
    final spacing = context.appSpacing.verticalSm;
    final provider = context.watch<LeaguesProvider>();
    final List<RankedLeague> leagues = provider.activeLeagues;
    final bool isMeter = context.read<SettingsProvider>().units == 'Meter';
    final DateTime now = DateTime.now();

    return Container(
      width: double.infinity,
      padding: dimensions.paddingCard,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(dimensions.radiusCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText.body(
                      'Active Leagues (${leagues.length})',
                      fontWeight: FontWeight.bold,
                    ),
                    AppText.body(_rankingCaption(provider)),
                  ],
                ),
              ),
              if (provider.isLoadingLocation)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator.adaptive(strokeWidth: 2),
                )
              else if (!provider.hasUserLocation &&
                  !provider.locationPermissionDeniedForever)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.my_location),
                  tooltip: 'Use my location',
                  onPressed: () => provider.fetchUserLocation(),
                ),
            ],
          ),
          if (provider.locationFetchError != null)
            AppText.bodySmall(
              provider.locationFetchError!,
              color: colors.error,
            ),
          const VerticalGap.small(),
          if (leagues.isEmpty)
            AppText.body(_emptyMessage(provider))
          else
            ListView.separated(
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: leagues.length,
              separatorBuilder: (_, _) => SizedBox(height: spacing),
              itemBuilder: (context, index) {
                final RankedLeague ranked = leagues[index];
                return LeagueRow(
                  league: ranked.league,
                  subtitle: activityLine(ranked, now, isMeter: isMeter),
                );
              },
            ),
        ],
      ),
    );
  }

  /// Says what the order actually means, so a list that is not sorted by
  /// distance does not silently pretend to be.
  String _rankingCaption(LeaguesProvider provider) {
    if (provider.hasUserLocation) return 'Nearest first';
    if (provider.locationPermissionDeniedForever) {
      return 'Enable location in Settings to sort by distance';
    }
    return 'Turn on location to sort by distance';
  }

  String _emptyMessage(LeaguesProvider provider) {
    return provider.searchTerm.isEmpty
        ? 'No leagues have played in the last '
              '${LeagueActivityService.activeWindow.inDays} days'
        : 'No active leagues match that search';
  }
}

/// "Next: Sat 26 Sep · 4.2 km" or "Last played 12 days ago · Norway".
///
/// Whatever put the league where it is in the list is what the row shows:
/// the distance it was ranked on when there is one, the country when that
/// was the tie-breaker instead.
String activityLine(
  RankedLeague ranked,
  DateTime now, {
  required bool isMeter,
}) {
  final String when = ranked.isUpcoming(now)
      ? 'Next: ${DateFormat('E d MMM').format(ranked.date)}'
      : 'Last played ${_agoLabel(now.difference(ranked.date))}';

  final double? distance = ranked.distanceMeters;
  final String? where = distance != null
      ? formatDistanceMeters(distance, isMeter: isMeter)
      : (ranked.league.location?.trim().isNotEmpty ?? false)
      ? ranked.league.location!.trim()
      : null;

  return where == null ? when : '$when · $where';
}

String _agoLabel(Duration ago) {
  final int days = ago.inDays;
  if (days <= 0) return 'today';
  if (days == 1) return 'yesterday';
  if (days < 14) return '$days days ago';
  return '${(days / 7).floor()} weeks ago';
}
