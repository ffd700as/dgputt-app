import 'package:dgputt/components/default_dialog.dart';
import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/components/loading_dialog.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class DeleteEvent extends StatelessWidget {
  final LeagueEventProvider value;

  const DeleteEvent({super.key, required this.value});

  @override
  Widget build(BuildContext context) {
    return AppButton.destructive(
      icon: Icons.delete,
      label: 'Delete Event',
      onPressed: () {
        showDefaultDialog(
          context: context,
          title: 'Delete Event',
          content: AppText.bodySmall(
            'Are you sure you want to delete this event?\n'
            'All data from the event will be lost.\n'
            'This action cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: Text(
                'Cancel',
                style: context.appText.body
                    .copyWith(fontWeight: FontWeight.bold)
                    .copyWith(color: context.appColors.secondary),
              ),
            ),
            TextButton(
              onPressed: () async {
                // The event screens are torn down as soon as the event is
                // removed, so the navigator is taken before awaiting.
                final NavigatorState navigator = Navigator.of(context);
                navigator.pop();
                showLoadingDialog(
                  context: context,
                  title: 'Deleting Event',
                  spinnerColor: context.appColors.error,
                );
                try {
                  await value.deleteEvent();
                } catch (_) {
                  navigator.pop(); // close loading dialog
                  if (context.mounted) {
                    showErrorSnackbar(
                      'Could not delete event',
                      'Check your connection and try again',
                      context,
                    );
                  }
                  return;
                }
                // loading dialog, then back to events
                navigator.pop();
                navigator.pop();
                navigator.pop();
                navigator.pop();
              },
              style: TextButton.styleFrom(
                backgroundColor: context.appColors.error,
              ),
              child: AppText.body(
                'Delete',
                fontWeight: FontWeight.bold,
                color: context.appColors.onSecondary,
              ),
            ),
          ],
        );
      },
    );
  }
}
