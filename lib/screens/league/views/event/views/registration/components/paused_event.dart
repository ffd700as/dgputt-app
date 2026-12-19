import 'package:material_ui/material_ui.dart';
import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class PausedEvent {
  static Future show(BuildContext context) {
    final description = Provider.of<LeagueEventProvider>(
      context,
      listen: false,
    ).description;

    return bottomSheetScrollcontrolled(
      context: context,
      header: 'Event Paused',
      content: [
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: AppText.body(
            'The event is currently paused. Please wait for the organizer to resume.',
            context: context,
            textAlign: TextAlign.center,
          ),
        ),
        if (description.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 16, right: 16, bottom: 16),
            child: AppText.bodySmall(
              description,
              color: context.appColors.textMuted,
              textAlign: TextAlign.center,
            ),
          ),
      ],
      height: 0.5,
    );
  }
}
