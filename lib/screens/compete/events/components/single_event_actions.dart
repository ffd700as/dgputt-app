import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/models/single_event_models.dart';
import 'package:dgputt/providers/single_events_provider.dart';
import 'package:dgputt/utils/single_event_permissions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Trailing actions for a single event: the follow (star) toggle and, for
/// users who may manage featured events, the feature toggle.
class SingleEventActions extends StatelessWidget {
  const SingleEventActions({super.key, required this.event, this.starColor});

  final SingleEventInstance event;

  /// Colour of the star when the event is not followed. Defaults to the
  /// muted text colour.
  final Color? starColor;

  @override
  Widget build(BuildContext context) {
    final provider = context.read<SingleEventsProvider>();
    final bool isStarred = context.select<SingleEventsProvider, bool>(
      (provider) => provider.favouriteEventIds.contains(event.id),
    );
    final String? user = FirebaseAuth.instance.currentUser?.uid;
    final bool canFeatureEvent =
        user != null && canManageSingleEventFeatured(user);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (canFeatureEvent)
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: (event.isFeatured ?? false) ? 'Unfeature' : 'Feature',
            icon: Icon(
              (event.isFeatured ?? false)
                  ? Icons.auto_awesome
                  : Icons.auto_awesome_outlined,
              color: context.appColors.secondary,
            ),
            onPressed: () async {
              final SingleEventInstance updatedEvent = event.copyWith(
                isFeatured: !(event.isFeatured ?? false),
              );
              try {
                await provider.updateFeatured(updatedEvent);
              } catch (_) {}
            },
          ),
        IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: isStarred ? 'Unfollow' : 'Follow',
          icon: Icon(isStarred ? Icons.star : Icons.star_border),
          color: isStarred
              ? context.appColors.primary
              : starColor ?? context.appColors.textMuted,
          onPressed: () async {
            final String? eventId = event.id;
            if (eventId == null) return;
            try {
              if (isStarred) {
                await provider.removeFavouriteEvent(eventId);
              } else {
                await provider.addFavouriteEvent(eventId);
              }
            } catch (_) {}
          },
        ),
      ],
    );
  }
}
