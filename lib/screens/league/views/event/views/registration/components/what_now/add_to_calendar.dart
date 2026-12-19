import 'dart:io';

import 'package:add_2_calendar/add_2_calendar.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/app_button.dart';

class AddToCalendar extends StatelessWidget {
  final LeagueEventProvider v;

  Event _createCalendarEvent(LeagueEvent activeEvent) {
    DateTime eventDate = DateTime.parse(activeEvent.date!);
    return Event(
      title: 'Putting League: ${activeEvent.title!}',
      description: activeEvent.description!,
      location: activeEvent.location!,
      startDate: eventDate,
      // A Flex event with an end spans its whole window.
      endDate:
          activeEvent.endDateTime ?? eventDate.add(const Duration(hours: 2)),
      iosParams: const IOSParams(reminder: Duration(minutes: 30)),
    );
  }

  const AddToCalendar({super.key, required this.v});
  @override
  Widget build(BuildContext context) {
    final String loc = Platform.localeName;

    String formattedDate = !loc.endsWith('US')
        ? DateFormat('MMM d y,')
              .add_jm()
              .format(DateTime.parse(v.activeEvent!.date!))
        : DateFormat('dd.MMM.y HH:mm')
              .format(DateTime.parse(v.activeEvent!.date!));
    Event calendarEvent = _createCalendarEvent(v.activeEvent!);

    bool lessThan6Hours = v.days == 0 && v.hours < 6;

    if (lessThan6Hours) {
      return Container();
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      margin: const EdgeInsets.symmetric(vertical: 5),
      decoration: BoxDecoration(
        color: context.appColors.secondary.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          AppText.body('Add Event to Calendar', fontWeight: FontWeight.bold),
          AppText.bodySmall(
            'Add the event to your calendar to help you show up on time.\n'
            'Event details like title, location and date are filled out for you.',
          ),
          const VerticalGap.small(),
          SizedBox(
            width: context.appView.logicalWidth * 0.69,
            child: AppButton.primary(
              label: formattedDate,
              onPressed:
                  (() => Add2Calendar.addEvent2Cal(calendarEvent))
                      as void Function()?,
              icon: Icons.calendar_today,
              isLoading: false,
            ),
          ),
        ],
      ),
    );
  }
}
