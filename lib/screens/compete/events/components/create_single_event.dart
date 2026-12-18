import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/models/entitlement.dart';
import 'package:dgputt/models/environment.dart';
import 'package:dgputt/providers/environment_provider.dart';
import 'package:dgputt/providers/revenuecat_provider.dart';
import 'package:dgputt/providers/single_events_provider.dart';
import 'package:dgputt/screens/league/views/league/components/create_event_form.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Full-width action that opens the create-event sheet.
class CreateSingleEvent extends StatelessWidget {
  const CreateSingleEvent({super.key});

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
      onPressed: () async {
        if (!hasAccess) {
          showErrorSnackbar(
            'Subscription required',
            'Free users can join events, but need a subscription to create events.',
            context,
          );
          return;
        }
        final Object? didCreateEvent = await bottomSheetScrollcontrolled(
          context: context,
          height: 0.9,
          header: 'Create Event',
          content: const [CreateEventForm(standaloneMode: true)],
        );
        if (!context.mounted || didCreateEvent != true) {
          return;
        }
        // Forced: the directory was just made stale by the event this sheet
        // created, so the cached copy must not win.
        await context.read<SingleEventsProvider>().initEvents(force: true);
      },
    );
  }
}
