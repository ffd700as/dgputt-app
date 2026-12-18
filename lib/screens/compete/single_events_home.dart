import 'package:dgputt/components/center_loading.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/providers/single_events_provider.dart';
import 'package:dgputt/screens/compete/events/components/about_single_events.dart';
import 'package:dgputt/screens/compete/events/components/create_single_event.dart';
import 'package:dgputt/screens/compete/events/components/favourite_single_events.dart';
import 'package:dgputt/screens/compete/events/components/featured_single_events.dart';
import 'package:dgputt/screens/compete/events/components/nearby_single_events.dart';
import 'package:dgputt/screens/compete/events/components/online_single_events.dart';
import 'package:dgputt/screens/compete/events/find_single_event_screen.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class SingleEventsHome extends StatefulWidget {
  const SingleEventsHome({super.key});

  @override
  State<SingleEventsHome> createState() => _SingleEventsHomeState();
}

class _SingleEventsHomeState extends State<SingleEventsHome> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || FirebaseAuth.instance.currentUser == null) {
        return;
      }
      context.read<SingleEventsProvider>().initEvents();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SingleEventsProvider>();
    final dimensions = context.appDimensions;
    final EdgeInsets pagePadding = dimensions.paddingPage;
    final EdgeInsets sectionPadding = EdgeInsets.symmetric(
      horizontal: pagePadding.left,
    );

    if (provider.isLoading) {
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
                    'Events',
                    fontWeight: FontWeight.bold,
                  ),
                  actions: [
                    IconButton(
                      tooltip: 'Search events',
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const FindSingleEventScreen(),
                        ),
                      ),
                      icon: const Icon(Icons.search),
                    ),
                    IconButton(
                      tooltip: 'Refresh',
                      onPressed: () => provider.initEvents(force: true),
                      icon: const Icon(Icons.refresh),
                    ),
                    const AboutSingleEvents(),
                  ],
                ),
                const SliverToBoxAdapter(
                  child: Column(
                    children: [VerticalGap.medium(), FeaturedSingleEvents()],
                  ),
                ),
                SliverPadding(
                  padding: sectionPadding.copyWith(top: 24),
                  sliver: const SliverToBoxAdapter(
                    child: FavouriteSingleEvents(),
                  ),
                ),
                SliverPadding(
                  padding: sectionPadding.copyWith(top: 24),
                  sliver: const NearbySingleEvents(),
                ),
                SliverPadding(
                  padding: sectionPadding.copyWith(bottom: pagePadding.bottom),
                  sliver: const OnlineSingleEvents(),
                ),
              ],
            ),
          ),
          // Kept outside the scroll view so it is always reachable.
          Padding(
            padding: sectionPadding.copyWith(top: 8, bottom: 8),
            child: const CreateSingleEvent(),
          ),
        ],
      ),
    );
  }
}
