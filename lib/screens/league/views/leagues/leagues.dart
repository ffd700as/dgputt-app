import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/providers/league/leagues_provider.dart';
import 'package:dgputt/components/center_loading.dart';
import 'package:dgputt/screens/league/views/leagues/components/about_leagues.dart';
import 'package:dgputt/screens/league/views/leagues/components/create_league.dart';
import 'package:dgputt/screens/league/views/leagues/components/favourite_leagues.dart';
import 'package:dgputt/screens/league/views/leagues/components/featured_leagues.dart';
import 'package:dgputt/screens/league/views/leagues/components/upcoming_events.dart';
import 'package:dgputt/screens/league/views/leagues/find_league_screen.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class Leagues extends StatefulWidget {
  const Leagues({super.key});

  @override
  State<Leagues> createState() => _LeaguesState();
}

class _LeaguesState extends State<Leagues> {
  // Kept from initState: dispose may not look the provider up.
  late final LeaguesProvider _leaguesProvider;

  @override
  void initState() {
    super.initState();
    _leaguesProvider = context.read<LeaguesProvider>();
    _leaguesProvider.startAutoCheckIn();
  }

  @override
  void dispose() {
    _leaguesProvider.stopAutoCheckIn();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final leaguesProvider = context.watch<LeaguesProvider>();
    final dimensions = context.appDimensions;
    final EdgeInsets pagePadding = dimensions.paddingPage;
    final EdgeInsets sectionPadding = EdgeInsets.symmetric(
      horizontal: pagePadding.left,
    );

    if (leaguesProvider.isLoading) {
      return const CenterLoading();
    }

    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: CustomScrollView(
              slivers: [
                SliverAppBar(
                  pinned: true,
                  expandedHeight: 0,
                  floating: false,
                  snap: false,
                  automaticallyImplyLeading: false,
                  title: AppText.heading2(
                    'Leagues',
                    fontWeight: FontWeight.bold,
                  ),
                  actions: [
                    IconButton(
                      tooltip: 'Search leagues',
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const FindLeagueScreen(),
                        ),
                      ),
                      icon: const Icon(Icons.search),
                    ),
                    IconButton(
                      tooltip: 'Refresh',
                      onPressed: () => leaguesProvider.initLeagues(),
                      icon: const Icon(Icons.refresh),
                    ),
                    const AboutLeagues(),
                  ],
                ),
                // FeaturedLeagues applies the page padding itself.
                const SliverToBoxAdapter(
                  child: Column(
                    children: [VerticalGap.medium(), FeaturedLeagues()],
                  ),
                ),
                SliverPadding(
                  padding: sectionPadding.copyWith(top: 8),
                  sliver: const SliverToBoxAdapter(child: UpcomingEvents()),
                ),
                SliverPadding(
                  padding: sectionPadding.copyWith(
                    top: 24,
                    bottom: pagePadding.bottom,
                  ),
                  sliver: const SliverToBoxAdapter(child: FavouriteLeagues()),
                ),
              ],
            ),
          ),
          // Kept outside the scroll view so it is always reachable.
          Padding(
            padding: sectionPadding.copyWith(top: 8, bottom: 8),
            child: const CreateLeague(),
          ),
        ],
      ),
    );
  }
}
