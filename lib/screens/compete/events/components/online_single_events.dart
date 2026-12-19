import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/single_event_models.dart';
import 'package:dgputt/providers/single_events_provider.dart';
import 'package:dgputt/design_system/section_header.dart';
import 'package:dgputt/screens/compete/events/components/single_event_row.dart';
import 'package:dgputt/services/league/league_next_event_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Events without a venue, which no distance applies to. Hidden entirely when
/// there are none.
class OnlineSingleEvents extends StatelessWidget {
  const OnlineSingleEvents({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<SingleEventsProvider>(
      builder: (context, provider, _) {
        final spacing = context.appSpacing.verticalSm;
        final DateTime now = DateTime.now();
        final List<SingleEventInstance> events =
            provider.events.where((event) {
              if (!event.isOnline) return false;
              if (provider.favouriteEventIds.contains(event.id)) {
                return false;
              }
              final DateTime? date = event.listDate();
              return date != null &&
                  LeagueNextEventService.isUpcoming(date, now);
            }).toList()..sort((a, b) {
              final DateTime aDate =
                  a.listDate() ?? DateTime.fromMillisecondsSinceEpoch(0);
              final DateTime bDate =
                  b.listDate() ?? DateTime.fromMillisecondsSinceEpoch(0);
              return aDate.compareTo(bDate);
            });

        if (events.isEmpty) {
          return const SliverToBoxAdapter(child: SizedBox.shrink());
        }

        return SliverMainAxisGroup(
          slivers: [
            const SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  VerticalGap.large(),
                  SectionHeader(title: 'Online', icon: Icons.public),
                  VerticalGap.small(),
                ],
              ),
            ),
            SliverList.separated(
              itemCount: events.length,
              separatorBuilder: (context, index) => SizedBox(height: spacing),
              // No distance: an online event has no venue to be far from.
              itemBuilder: (context, index) =>
                  SingleEventRow(event: events[index]),
            ),
          ],
        );
      },
    );
  }
}
