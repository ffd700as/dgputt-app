import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/single_event_models.dart';
import 'package:dgputt/providers/single_events_provider.dart';
import 'package:dgputt/design_system/section_header.dart';
import 'package:dgputt/screens/compete/events/components/single_event_row.dart';
import 'package:material_ui/material_ui.dart';
import 'package:implicitly_animated_reorderable_list_2/implicitly_animated_reorderable_list_2.dart';
import 'package:implicitly_animated_reorderable_list_2/transitions.dart';
import 'package:provider/provider.dart';

/// The events the user follows, shown above the general listing.
class FavouriteSingleEvents extends StatelessWidget {
  const FavouriteSingleEvents({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<SingleEventsProvider>(
      builder: (context, provider, _) {
        final spacing = context.appSpacing.verticalSm;
        final List<SingleEventInstance> favourites =
            provider.events
                .where((event) => provider.favouriteEventIds.contains(event.id))
                .toList()
              ..sort((a, b) {
                final DateTime aDate =
                    a.listDate() ?? DateTime.fromMillisecondsSinceEpoch(0);
                final DateTime bDate =
                    b.listDate() ?? DateTime.fromMillisecondsSinceEpoch(0);
                return aDate.compareTo(bDate);
              });

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionHeader(title: 'Following', icon: Icons.star),
            const VerticalGap.small(),
            if (favourites.isEmpty)
              AppText.body('Star an event to quickly access it here.')
            else
              ImplicitlyAnimatedList<SingleEventInstance>(
                items: favourites,
                areItemsTheSame: (oldItem, newItem) => oldItem.id == newItem.id,
                insertDuration: const Duration(milliseconds: 600),
                removeDuration: const Duration(milliseconds: 600),
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemBuilder: (context, animation, event, index) {
                  return SizeFadeTransition(
                    animation: animation,
                    curve: Curves.easeInOut,
                    child: Padding(
                      padding: EdgeInsets.only(bottom: spacing),
                      child: SingleEventRow(
                        event: event,
                        style: SingleEventRowStyle.followed,
                        distanceMeters: provider.distanceToEvent(event),
                      ),
                    ),
                  );
                },
              ),
          ],
        );
      },
    );
  }
}
