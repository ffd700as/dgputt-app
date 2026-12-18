import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/providers/league/leagues_provider.dart';
import 'package:dgputt/screens/league/views/league/league.dart';
import 'package:dgputt/services/countries/countries.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Visual treatment of a [LeagueRow].
enum LeagueRowStyle {
  /// Default card on the page background.
  plain,

  /// Followed leagues: tinted with the primary colour and a coloured edge.
  followed,

  /// Featured leagues: tinted with the secondary blue.
  featured,
}

/// Compact league row: country flag (or initial), title and the follow toggle.
class LeagueRow extends StatelessWidget {
  const LeagueRow({
    super.key,
    required this.league,
    this.style = LeagueRowStyle.plain,
    this.subtitle,
  });

  final LeagueInstance league;
  final LeagueRowStyle style;

  /// A supporting line under the title, such as when the league last played
  /// and how far away it is. Omitted when there is nothing to say.
  final String? subtitle;

  /// Users who may toggle which leagues are featured.
  static const Set<String> _featureAdminIds = <String>{
    'LvbYJaD4w3Uu3hCkfDQSQMvhdcA3',
    '2D2S7JrrhrVro16Rs2pIkGP5H8G3',
  };

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final dimensions = context.appDimensions;
    final leaguesProvider = context.read<LeaguesProvider>();
    // Depend only on this league's follow state, so unrelated provider
    // changes don't rebuild every row.
    final bool isStarred = context.select<LeaguesProvider, bool>(
      (provider) => provider.favouriteLeagueIds.contains(league.id),
    );
    final String? user = FirebaseAuth.instance.currentUser?.uid;
    final bool canFeature = user != null && _featureAdminIds.contains(user);

    final String title = (league.title ?? '').trim();
    final Color background = switch (style) {
      LeagueRowStyle.plain => colors.surface,
      LeagueRowStyle.followed => colors.primary.withValues(alpha: 0.13),
      LeagueRowStyle.featured => colors.secondary.withValues(alpha: 0.07),
    };
    final Color? edge = switch (style) {
      LeagueRowStyle.plain => colors.textMuted,
      LeagueRowStyle.followed => colors.primary,
      LeagueRowStyle.featured => null,
    };

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(dimensions.radiusCard),
      ),
      child: InkWell(
        onTap: () {
          context.read<ActiveLeagueProvider>().setActiveLeague(league);
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const League()),
          );
        },
        child: Container(
          decoration: BoxDecoration(
            color: background,
            // Non-uniform border is allowed here because the rounded corners
            // are clipped by the Card, not by this decoration.
            border: edge == null
                ? null
                : Border(left: BorderSide(color: edge, width: 4)),
          ),
          padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
          child: Row(
            children: [
              _LeagueAvatar(
                league: league,
                title: title,
                style: style,
                onTap: canFeature
                    ? () async {
                        league.isFeatured = !(league.isFeatured ?? false);
                        await leaguesProvider.updateFeatured(league);
                      }
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: AppText.body(
                            title.isNotEmpty ? title : 'Untitled league',
                            fontWeight: FontWeight.bold,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty)
                      AppText.bodySmall(
                        subtitle!,
                        color: colors.textMuted,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: isStarred ? 'Unfollow' : 'Follow',
                icon: Icon(isStarred ? Icons.star : Icons.star_border),
                color: isStarred ? colors.primary : colors.textMuted,
                onPressed: () async {
                  final String? leagueId = league.id;
                  if (leagueId == null) return;
                  if (isStarred) {
                    await leaguesProvider.removeFavouriteLeague(leagueId);
                  } else {
                    await leaguesProvider.addFavouriteLeague(leagueId);
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Round leading badge: the league's country flag, or its initial when the
/// league has no country. Tapping it toggles the featured flag for admins.
class _LeagueAvatar extends StatelessWidget {
  const _LeagueAvatar({
    required this.league,
    required this.title,
    required this.style,
    this.onTap,
  });

  final LeagueInstance league;
  final String title;
  final LeagueRowStyle style;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final String location = league.location ?? '';
    // Featured leagues keep the blue badge wherever the row is shown, so a
    // featured league stays recognisable under Following as well.
    final bool isFeatured =
        style == LeagueRowStyle.featured || (league.isFeatured ?? false);

    return GestureDetector(
      onTap: onTap,
      child: CircleAvatar(
        radius: 20,
        backgroundColor: isFeatured
            ? colors.secondary.withValues(alpha: 0.14)
            : colors.surface,
        child: location.isNotEmpty
            ? AppText.heading2(getCountryFlag(location))
            : AppText.body(
                title.isNotEmpty ? title.characters.first.toUpperCase() : '?',
                fontWeight: FontWeight.bold,
              ),
      ),
    );
  }
}
