import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/models/entitlement.dart';
import 'package:dgputt/models/environment.dart';
import 'package:dgputt/providers/environment_provider.dart';
import 'package:dgputt/providers/revenuecat_provider.dart';
import 'package:dgputt/screens/league/views/league/components/create_event_form.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';

/// Full-width action that opens the create-event sheet, the same button as on
/// the single events page.
class CreateEvent extends StatelessWidget {
  const CreateEvent({super.key});

  @override
  Widget build(BuildContext context) {
    final entitlement = context.watch<RevenueCatProvider>().entitlement;
    final bool isDev =
        context.watch<EnvironmentProvider>().currentEnv == Environment.dev;
    final bool hasAccess = entitlement == Entitlement.fullAccess || isDev;

    return AppButton.outlined(
      label: 'New event',
      icon: hasAccess ? Icons.add : Icons.lock_outline,
      width: double.infinity,
      onPressed: () {
        if (!hasAccess) {
          showErrorSnackbar(
            'Subscription required',
            'Free users can join events, but need a subscription to create events.',
            context,
          );
          return;
        }
        _showCreateEventForm(context);
      },
    );
  }

  /// Opens the create event form in a bottom sheet.
  Future<void> _showCreateEventForm(BuildContext context) async {
    final activeLeague = context.read<ActiveLeagueProvider>();

    final Object? didCreateEvent = await bottomSheetScrollcontrolled(
      context: context,
      height: 0.9,
      header: 'Create Event',
      content: const [CreateEventForm()],
    );

    if (didCreateEvent == true) {
      // Refresh league data only when a new event was actually created.
      activeLeague.refreshLeagueData(true);
    }
  }
}
