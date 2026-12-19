import 'package:dgputt/components/center_loading.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/single_event_models.dart';
import 'package:dgputt/providers/single_events_provider.dart';
import 'package:dgputt/screens/compete/events/components/single_event_row.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class FindSingleEventScreen extends StatefulWidget {
  const FindSingleEventScreen({super.key});

  @override
  State<FindSingleEventScreen> createState() => _FindSingleEventScreenState();
}

class _FindSingleEventScreenState extends State<FindSingleEventScreen> {
  late final TextEditingController _searchController;
  final FocusNode _searchFocusNode = FocusNode();
  bool _showAllNearby = false;
  bool _showAllOnline = false;
  late final SingleEventsProvider _provider;

  static const int _previewCount = 4;

  @override
  void initState() {
    super.initState();
    _provider = context.read<SingleEventsProvider>();
    _searchController = TextEditingController(text: _provider.searchTerm);
    _searchController.addListener(() {
      _provider.setSearchTerm(_searchController.text);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || FirebaseAuth.instance.currentUser == null) return;
      _provider.initEvents();
    });
  }

  @override
  void dispose() {
    // Defer notifyListeners() until after the frame so we don't call it
    // while the framework is still tearing down the widget tree.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _provider.setSearchTerm('');
    });
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<SingleEventsProvider>();
    final dimensions = context.appDimensions;
    final pagePadding = dimensions.paddingPage;

    return Scaffold(
      body: SafeArea(
        child: provider.isLoading
            ? const CenterLoading()
            : ListView(
                padding: pagePadding,
                children: [
                  Row(
                    children: [
                      BackButton(onPressed: () => Navigator.pop(context)),
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          focusNode: _searchFocusNode,
                          autofocus: true,
                          decoration: const InputDecoration(
                            hintText: 'Search active events',
                            prefixIcon: Icon(Icons.search),
                            border: InputBorder.none,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => provider.initEvents(force: true),
                        icon: const Icon(Icons.refresh),
                      ),
                    ],
                  ),
                  const VerticalGap.small(),
                  _NearbyEventsSection(
                    events: provider.nearbyEvents,
                    showAll: _showAllNearby,
                    hasLocation: provider.hasUserLocation,
                    isLoadingLocation: provider.isLoadingLocation,
                    locationDeniedForever:
                        provider.locationPermissionDeniedForever,
                    locationFetchError: provider.locationFetchError,
                    previewCount: _previewCount,
                    onToggleShowAll: () =>
                        setState(() => _showAllNearby = !_showAllNearby),
                    onRequestLocation: () => provider.fetchUserLocation(),
                  ),
                  const VerticalGap.medium(),
                  _OnlineEventsSection(
                    events: provider.onlineEvents,
                    showAll: _showAllOnline,
                    previewCount: _previewCount,
                    onToggleShowAll: () =>
                        setState(() => _showAllOnline = !_showAllOnline),
                  ),
                  const VerticalGap.medium(),
                  _PastEventsSection(events: provider.pastEvents),
                ],
              ),
      ),
    );
  }
}

class _NearbyEventsSection extends StatelessWidget {
  const _NearbyEventsSection({
    required this.events,
    required this.showAll,
    required this.hasLocation,
    required this.isLoadingLocation,
    required this.locationDeniedForever,
    required this.previewCount,
    required this.onToggleShowAll,
    required this.onRequestLocation,
    this.locationFetchError,
  });

  final List<SingleEventInstance> events;
  final bool showAll;
  final bool hasLocation;
  final bool isLoadingLocation;
  final bool locationDeniedForever;
  final String? locationFetchError;
  final int previewCount;
  final VoidCallback onToggleShowAll;
  final VoidCallback onRequestLocation;

  @override
  Widget build(BuildContext context) {
    final dimensions = context.appDimensions;
    final spacing = context.appSpacing.verticalSm;
    final visibleEvents = showAll ? events : events.take(previewCount).toList();
    final String sectionTitle = hasLocation
        ? 'Nearby Events'
        : 'Upcoming Events';

    return Container(
      width: double.infinity,
      padding: dimensions.paddingCard,
      decoration: BoxDecoration(
        color: context.appColors.surface,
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
                    AppText.body(sectionTitle, fontWeight: FontWeight.bold),
                    if (hasLocation)
                      AppText.bodySmall(
                        'Sorted by distance',
                        color: context.appColors.textMuted,
                      )
                    else if (locationDeniedForever)
                      AppText.bodySmall(
                        'Enable location in Settings to sort by distance',
                        color: context.appColors.textMuted,
                      )
                    else if (locationFetchError != null)
                      AppText.bodySmall(
                        locationFetchError!,
                        color: context.appColors.error,
                      ),
                  ],
                ),
              ),
              if (isLoadingLocation)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator.adaptive(strokeWidth: 2),
                )
              else if (!hasLocation && !locationDeniedForever)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.my_location),
                  tooltip: 'Use my location',
                  onPressed: onRequestLocation,
                ),
            ],
          ),
          const VerticalGap.small(),
          if (events.isEmpty)
            AppText.body('No events found')
          else ...[
            ListView.builder(
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: visibleEvents.length,
              itemBuilder: (context, index) {
                final SingleEventInstance event = visibleEvents[index];
                final double? distanceMeters = context
                    .read<SingleEventsProvider>()
                    .distanceToEvent(event);
                return Padding(
                  padding: EdgeInsets.only(
                    bottom: index == visibleEvents.length - 1 ? 0 : spacing,
                  ),
                  child: SingleEventRow(
                    event: event,
                    distanceMeters: distanceMeters,
                  ),
                );
              },
            ),
            if (events.length > previewCount) ...[
              const VerticalGap.small(),
              GestureDetector(
                onTap: onToggleShowAll,
                child: Center(
                  child: AppText.body(
                    showAll ? 'Show less' : 'Show all ${events.length} events',
                    color: context.appColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _OnlineEventsSection extends StatelessWidget {
  const _OnlineEventsSection({
    required this.events,
    required this.showAll,
    required this.previewCount,
    required this.onToggleShowAll,
  });

  final List<SingleEventInstance> events;
  final bool showAll;
  final int previewCount;
  final VoidCallback onToggleShowAll;

  @override
  Widget build(BuildContext context) {
    final dimensions = context.appDimensions;
    final spacing = context.appSpacing.verticalSm;
    final visibleEvents = showAll ? events : events.take(previewCount).toList();

    return Container(
      width: double.infinity,
      padding: dimensions.paddingCard,
      decoration: BoxDecoration(
        color: context.appColors.surface,
        borderRadius: BorderRadius.circular(dimensions.radiusCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.public, size: 16),
              const SizedBox(width: 6),
              AppText.body('Online Events', fontWeight: FontWeight.bold),
            ],
          ),
          const VerticalGap.small(),
          if (events.isEmpty)
            AppText.body('No online events found')
          else ...[
            ListView.builder(
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: visibleEvents.length,
              itemBuilder: (context, index) {
                return Padding(
                  padding: EdgeInsets.only(
                    bottom: index == visibleEvents.length - 1 ? 0 : spacing,
                  ),
                  child: SingleEventRow(event: visibleEvents[index]),
                );
              },
            ),
            if (events.length > previewCount) ...[
              const VerticalGap.small(),
              GestureDetector(
                onTap: onToggleShowAll,
                child: Center(
                  child: AppText.body(
                    showAll
                        ? 'Show less'
                        : 'Show all ${events.length} online events',
                    color: context.appColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// Events already held, not followed, and so no longer worth a place in
/// Nearby or Online. Collapsed by default: this is a record to dig into, not
/// something to compete with events still worth joining.
class _PastEventsSection extends StatelessWidget {
  const _PastEventsSection({required this.events});

  final List<SingleEventInstance> events;

  @override
  Widget build(BuildContext context) {
    if (events.isEmpty) return const SizedBox.shrink();

    final dimensions = context.appDimensions;
    final spacing = context.appSpacing.verticalSm;

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: context.appColors.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(dimensions.radiusCard),
      ),
      child: ExpansionTile(
        title: AppText.body(
          'Past Events (${events.length})',
          fontWeight: FontWeight.bold,
        ),
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              dimensions.paddingCard.left,
              0,
              dimensions.paddingCard.right,
              dimensions.paddingCard.bottom,
            ),
            child: Column(
              children: List<Widget>.generate(events.length, (index) {
                return Padding(
                  padding: EdgeInsets.only(
                    bottom: index == events.length - 1 ? 0 : spacing,
                  ),
                  child: SingleEventRow(event: events[index]),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}
