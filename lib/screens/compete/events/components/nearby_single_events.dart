import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/single_event_models.dart';
import 'package:dgputt/providers/single_events_provider.dart';
import 'package:dgputt/design_system/section_header.dart';
import 'package:dgputt/screens/compete/events/components/single_event_row.dart';
import 'package:dgputt/services/league/league_next_event_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';

enum _EventSort { date, distance }

/// Events further away than this are left to the search screen.
const double _nearbyRadiusMeters = 50000;

/// Events with a venue within [_nearbyRadiusMeters] that the user does not
/// already follow, sorted by date or by distance.
///
/// Nothing is listed until the user shares their location - without it there
/// is no way to tell what is near - so a prompt is shown instead.
class NearbySingleEvents extends StatefulWidget {
  const NearbySingleEvents({super.key});

  @override
  State<NearbySingleEvents> createState() => _NearbySingleEventsState();
}

class _NearbySingleEventsState extends State<NearbySingleEvents> {
  _EventSort _sort = _EventSort.date;

  void _toggleSort() {
    setState(() {
      _sort = _sort == _EventSort.date ? _EventSort.distance : _EventSort.date;
    });
  }

  List<SingleEventInstance> _sorted(SingleEventsProvider provider) {
    final DateTime now = DateTime.now();
    final List<SingleEventInstance> events = provider.events.where((event) {
      if (provider.favouriteEventIds.contains(event.id)) return false;
      if (event.isOnline) return false;
      final DateTime? date = event.listDate();
      if (date == null || !LeagueNextEventService.isUpcoming(date, now)) {
        return false;
      }
      final double? distance = provider.distanceToEvent(event);
      return distance != null && distance <= _nearbyRadiusMeters;
    }).toList();

    int byDate(SingleEventInstance a, SingleEventInstance b) {
      final DateTime aDate =
          a.listDate() ?? DateTime.fromMillisecondsSinceEpoch(0);
      final DateTime bDate =
          b.listDate() ?? DateTime.fromMillisecondsSinceEpoch(0);
      return aDate.compareTo(bDate);
    }

    if (_sort == _EventSort.date) {
      events.sort(byDate);
      return events;
    }

    events.sort((a, b) {
      final double aDistance = provider.distanceToEvent(a)!;
      final double bDistance = provider.distanceToEvent(b)!;
      final int byDistance = aDistance.compareTo(bDistance);
      return byDistance != 0 ? byDistance : byDate(a, b);
    });
    return events;
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<SingleEventsProvider>(
      builder: (context, provider, _) {
        final colors = context.appColors;
        final spacing = context.appSpacing.verticalSm;
        final bool hasLocation = provider.hasUserLocation;
        final List<SingleEventInstance> events = hasLocation
            ? _sorted(provider)
            : const <SingleEventInstance>[];

        // A sliver group so the list stays lazy: with every active event in
        // the database in this section, building them all up front makes the
        // whole page janky.
        return SliverMainAxisGroup(
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SectionHeader(
                    title: 'Nearby',
                    trailing: hasLocation
                        ? InkWell(
                            onTap: _toggleSort,
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  AppText.bodySmall(
                                    _sort == _EventSort.date
                                        ? 'Date'
                                        : 'Distance',
                                    color: colors.ctaPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    Icons.swap_vert,
                                    size: 16,
                                    color: colors.ctaPrimary,
                                  ),
                                ],
                              ),
                            ),
                          )
                        : null,
                  ),
                  const VerticalGap.small(),
                  if (!hasLocation)
                    const _LocationPermissionPrompt()
                  else if (events.isEmpty)
                    AppText.bodySmall(
                      'No events within 50 km right now. '
                      'Search to find events further away.',
                      color: colors.textMuted,
                    ),
                ],
              ),
            ),
            SliverList.separated(
              itemCount: events.length,
              separatorBuilder: (context, index) => SizedBox(height: spacing),
              itemBuilder: (context, index) => SingleEventRow(
                event: events[index],
                distanceMeters: provider.distanceToEvent(events[index]),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Shown in place of the list while the app has no location fix: tapping it
/// asks for permission, or opens Settings once the user has denied it for
/// good.
class _LocationPermissionPrompt extends StatelessWidget {
  const _LocationPermissionPrompt();

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final dimensions = context.appDimensions;
    final provider = context.watch<SingleEventsProvider>();
    final bool deniedForever = provider.locationPermissionDeniedForever;

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(dimensions.radiusCard),
      ),
      child: InkWell(
        onTap: provider.isLoadingLocation
            ? null
            : () async {
                if (deniedForever) {
                  await Geolocator.openAppSettings();
                  return;
                }
                await provider.fetchUserLocation();
              },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              if (provider.isLoadingLocation)
                const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator.adaptive(strokeWidth: 2),
                )
              else
                Icon(
                  deniedForever ? Icons.location_off : Icons.location_searching,
                  color: colors.ctaPrimary,
                  size: 24,
                ),
              const SizedBox(width: 12),
              Expanded(
                child: AppText.body(
                  deniedForever
                      ? 'Location is turned off for dgputt. Open Settings to '
                            'allow it and see events near you.'
                      : provider.locationFetchError ??
                            'Share your location to see events near you.',
                  maxLines: 3,
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right, color: colors.textMuted, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}
