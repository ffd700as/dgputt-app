import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/entitlement.dart';
import 'package:dgputt/models/environment.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/providers/environment_provider.dart';
import 'package:dgputt/providers/revenuecat_provider.dart';
import 'package:dgputt/screens/league/components/league_loading.dart';
import 'package:dgputt/screens/league/views/league/components/create_event.dart';
import 'package:dgputt/screens/league/views/league/components/league_appbar_actions.dart';
import 'package:dgputt/screens/league/views/league/views/events/events.dart';
import 'package:dgputt/screens/league/views/league/views/leaderboard/leaderboard.dart';
import 'package:dgputt/screens/league/views/league/views/players/players.dart';
import 'package:dgputt/screens/league/views/league/components/your_rounds_tile.dart';
import 'package:dgputt/providers/league/active_league/your_rounds_provider.dart';
import 'package:dgputt/screens/paywall/subscribe_body.dart';
import 'package:dgputt/services/countries/countries.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

/// Main League screen widget displaying league details and tabs for events, leaderboard, and stats.
class League extends StatelessWidget {
  const League({super.key});

  /// Builds the League screen UI.
  /// Uses a Consumer to listen to ActiveLeagueProvider for league data and loading state.
  @override
  Widget build(BuildContext context) {
    final String user = FirebaseAuth.instance.currentUser!.uid;
    final entitlement = Provider.of<RevenueCatProvider>(context).entitlement;
    final bool isDev =
        Provider.of<EnvironmentProvider>(context).currentEnv == Environment.dev;
    final bool hasAccess = entitlement == Entitlement.fullAccess || isDev;
    final ThemeData theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;
    // Colors used for Stormputt format leagues
    final stormputtColors = isDark
        ? [
            const Color.fromARGB(255, 86, 73, 0),
            const Color.fromARGB(255, 0, 44, 75),
          ]
        : [const Color(0xFFFFD700), const Color(0xFF2DA4FA)];

    // Colors used for Cornhole format leagues
    final cornholeColors = isDark
        ? [
            const Color.fromARGB(255, 0, 29, 80),
            const Color.fromARGB(255, 72, 4, 0),
          ]
        : [context.gameColors.cornholeAccent, context.gameColors.cornhole];

    return Consumer<ActiveLeagueProvider>(
      builder: (context, value, _) {
        // Show loading widget while league data is being fetched
        if (value.loadingLeague) {
          return const LeagueLoading();
        }
        // Show message if league has been deleted or is unavailable
        if (value.activeLeague == null) {
          return const Center(child: Text('League Deleted'));
        }

        final LeagueInstance league = value.activeLeague!;
        final bool isAdmin = value.isAdmin;
        final EventFormat primaryFormat =
            league.format ??
            ((league.events != null && league.events!.isNotEmpty)
                ? league.events!.first.format
                : null) ??
            EventFormat.stormputt;

        return Scaffold(
          body: DefaultTabController(
            length: 4, // Number of tabs: Events, Players, Leaderboard, Stats
            child: NestedScrollView(
              headerSliverBuilder:
                  (BuildContext context, bool innerBoxIsScrolled) {
                    return [
                      SliverAppBar(
                        pinned: true,
                        floating: false,
                        snap: false,
                        expandedHeight: 200.0,
                        backgroundColor: context.appColors.background
                            .withValues(alpha: 0),
                        // Show league title only when appbar is collapsed
                        title: innerBoxIsScrolled
                            ? AppText.heading2(league.title ?? '')
                            : null,
                        actions: [
                          // Refresh button to reload league data
                          IconButton(
                            onPressed: () => value.refreshLeagueData(true),
                            icon: const Icon(Icons.refresh),
                          ),
                          // Show admin actions if user is admin
                          if (isAdmin) const LeagueAppBarActions(),
                        ],
                        flexibleSpace: DecoratedBox(
                          decoration: BoxDecoration(
                            // Gradient background based on league format
                            gradient: LinearGradient(
                              colors:
                                  (primaryFormat == EventFormat.stormputt ||
                                      primaryFormat == EventFormat.stations)
                                  ? stormputtColors
                                  : cornholeColors,
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                          child: FlexibleSpaceBar(
                            background: Container(
                              alignment: Alignment.center,
                              padding: const EdgeInsets.only(bottom: 40),
                              width: double.infinity,
                              decoration: BoxDecoration(
                                // Same gradient as above for consistency
                                gradient: LinearGradient(
                                  colors:
                                      (primaryFormat == EventFormat.stormputt ||
                                          primaryFormat == EventFormat.stations)
                                      ? stormputtColors
                                      : cornholeColors,
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Row(
                                    children: [
                                      // League image widget
                                      _buildImage(league),
                                      // League title and location info
                                      _buildTitleAndLocation(
                                        context,
                                        league,
                                        primaryFormat,
                                      ),
                                    ],
                                  ),
                                  const VerticalGap.medium(),
                                ],
                              ),
                            ),
                          ),
                        ),
                        bottom: TabBar(
                          isScrollable: false,
                          indicatorColor: context.appColors.secondary,
                          labelStyle: context.appText.bodySmall.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                          unselectedLabelStyle: context.appText.bodySmall,
                          dividerColor: context.appColors.surface.withValues(
                            alpha: 0,
                          ),
                          // Four tabs share the width, so the default 16px side
                          // padding left "Leaderboard" cut off. Tighter padding
                          // gives it room, and each label shrinks to fit rather
                          // than truncating on the narrowest phones.
                          labelPadding: EdgeInsets.symmetric(
                            horizontal: context.appDimensions.paddingSmall.left,
                          ),
                          // Tabs for navigating between Events, Players, Leaderboard, and Stats
                          tabs: const [
                            _LeagueTab('Events'),
                            _LeagueTab('Players'),
                            _LeagueTab('Leaderboard'),
                            _LeagueTab('Stats'),
                          ],
                        ),
                      ),
                    ];
                  },
              // TabBarView showing content for each tab
              body: TabBarView(
                children: [
                  const Events(), // Events tab content
                  const Players(), // Active players this season, by rating
                  const Leaderboard(), // Leaderboard is free for all users
                  // Show different stats view based on league format
                  hasAccess
                      ? YourRoundsTile(
                          user: user,
                          formatFilter: () {
                            if (primaryFormat == EventFormat.cornhole) {
                              return StatsFormatFilter.cornhole;
                            }
                            if (primaryFormat == EventFormat.stations) {
                              return StatsFormatFilter.stations;
                            }
                            if (primaryFormat == EventFormat.stormputt) {
                              return StatsFormatFilter.stormputt;
                            }
                            return null;
                          }(),
                        )
                      : const _PaywallTabView(),
                ],
              ),
            ),
          ),
          // Show floating action button to create new event if user is admin
          floatingActionButton: isAdmin ? const CreateEvent() : null,
        );
      },
    );
  }

  /// Builds the column displaying league title, competition type, format and location.
  Column _buildTitleAndLocation(
    BuildContext context,
    LeagueInstance league,
    EventFormat? format,
  ) {
    final String? activeSeasonTitle = () {
      final String? id = league.activeSeasonId;
      if (id == null || league.seasons == null) return null;
      final match = league.seasons!.firstWhere(
        (s) => s.id == id,
        orElse: () => LeagueSeason(id: id, title: ''),
      );
      return match.title.isNotEmpty ? match.title : null;
    }();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // League title text
        AppText.heading2(league.title ?? ''),
        if (activeSeasonTitle != null)
          Padding(
            padding: const EdgeInsets.only(top: 4.0),
            child: AppText.bodySmall(activeSeasonTitle),
          ),
        Row(
          children: [
            Row(
              children: [
                // Country flag emoji for league location
                AppText.heading2(getCountryFlag(league.location ?? '')),
                // Location text
                AppText.body(league.location ?? ''),
              ],
            ),
          ],
        ),
      ],
    );
  }

  /// Builds the league image widget with rounded corners and fallback image.
  Padding _buildImage(LeagueInstance league) {
    final String? url = league.imagePath;
    final bool hasImage = (url ?? '').isNotEmpty;
    final Widget thumb = ClipRRect(
      borderRadius: BorderRadius.circular(50),
      child: hasImage
          ? FadeInImage.assetNetwork(
              placeholder: 'assets/images/dgp_only_logo.png',
              image: url!,
              height: 69,
              width: 69,
              fit: BoxFit.cover,
              imageErrorBuilder: (context, error, stackTrace) {
                return Image.asset(
                  'assets/images/dgp_logo.png',
                  height: 69,
                  width: 69,
                  fit: BoxFit.cover,
                );
              },
            )
          : Image.asset(
              'assets/images/dgp_logo.png',
              width: 69,
              height: 69,
              fit: BoxFit.cover,
            ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: hasImage
          ? Builder(
              builder: (buildContext) => GestureDetector(
                onTap: () => _showImageDialog(buildContext, url!),
                child: thumb,
              ),
            )
          : thumb,
    );
  }

  void _showImageDialog(BuildContext context, String imageUrl) {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close',
      barrierColor: context.appColors.onBackground.withValues(alpha: 0.85),
      transitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (context, _, __) {
        return GestureDetector(
          onTap: () => Navigator.of(context).pop(),
          child: Scaffold(
            backgroundColor: context.appColors.surface.withValues(alpha: 0),
            body: Center(
              child: InteractiveViewer(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: ClipOval(
                    child: FadeInImage.assetNetwork(
                      placeholder: 'assets/images/dgp_only_logo.png',
                      image: imageUrl,
                      fit: BoxFit.cover,
                      imageErrorBuilder: (context, error, stackTrace) {
                        return Image.asset(
                          'assets/images/dgp_logo.png',
                          fit: BoxFit.cover,
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A league tab label that scales down to fit instead of being cut off.
///
/// Plain [Text] on purpose: the [TabBar]'s label styles reach it through the
/// default text style, which is what keeps the selected tab bold.
class _LeagueTab extends StatelessWidget {
  const _LeagueTab(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Tab(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(label, maxLines: 1, softWrap: false),
      ),
    );
  }
}

class _PaywallTabView extends StatelessWidget {
  const _PaywallTabView();

  @override
  Widget build(BuildContext context) {
    return const Center(child: SubscribeBody(onlyButton: false));
  }
}
