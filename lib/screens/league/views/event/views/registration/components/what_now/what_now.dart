import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/components/default_buttons.dart';
import 'package:dgputt/constants/constants.dart';
import 'package:dgputt/models/check_in_mode.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dgputt/utils/flex_window_format.dart';

import 'add_to_calendar.dart';
import 'event_starts_in.dart';
import 'what_now_container.dart';

import 'package:dgputt/design_system/app_theme_extension.dart';

class WhatNow extends StatelessWidget {
  final LeagueEventProvider v;

  const WhatNow({super.key, required this.v});

  @override
  Widget build(BuildContext context) {
    return ActionButton(
      text: 'What Now?',
      color: context.appColors.secondary,
      press: () => showWhatNowSheet(context, v),
    );
  }

  void showWhatNowSheet(BuildContext context, LeagueEventProvider v) {
    bottomSheetScrollcontrolled(
      context: context,
      height: 0.9,
      header: 'What Now?',
      content: [
        Divider(color: context.appColors.textPrimary.withValues(alpha: 0.5)),
        EventStartsIn(v: v),
        AddToCalendar(v: v),
        if (v.checkInMode == CheckInMode.admin)
          WhatNowContainer(
            bgColor: context.appColors.success,
            header: 'Check in',
            content:
                'An admin checks players in when they arrive.\n'
                'Find the admin at the event location to be checked in before you start.',
          )
        else if (v.checkInMode == CheckInMode.auto)
          WhatNowContainer(
            bgColor: context.appColors.success,
            header: 'Check in',
            content:
                'If you are within ${CheckInMode.autoCheckInRadiusMeters.round()} m of the venue 15 minutes before the event starts, you are checked in automatically while the app is open.\n'
                'Otherwise a "Check In" button appears at the same time.'
                '${v.autoCheckInHint == null ? '' : '\n${v.autoCheckInHint}'}',
          )
        else if (v.checkInMode == CheckInMode.player)
          WhatNowContainer(
            bgColor: context.appColors.success,
            header: 'Check in',
            content:
                'A "Check In" button will appear in the app 15 minutes before the event starts.\n'
                'Please check in as soon as you arrive at the event location.',
          ),
        _formatInfo(v),
        if (v.eventType == EventType.classic)
          WhatNowContainer(
            bgColor: context.gameColors.roundHighlight,
            header: 'Putt & Register scores',
            content: v.eventFormat == EventFormat.stormputt
                ? 'Take turns and complete all putts required in the Stormputt format.\n'
                      'One player per group will register the hits in the app.'
                : 'Each player in a match does two putts on the same basket.\n'
                      '1 hit = 1 point. 2 hits = 3 points. 0 hits = 0 points.\n'
                      'One player per match will register the scores in the app.',
          ),
      ],
    );
  }

  Widget _formatInfo(LeagueEventProvider v) {
    if (v.eventType == EventType.classic &&
        v.eventFormat != EventFormat.cornhole) {
      return const WhatNowContainer(
        bgColor: kLightPurpleC,
        header: 'Classic Groups',
        content:
            'When the event starts, the TD will assign everyone to groups.\n'
            'The groups will be displayed in the app.\n'
            'Players within a group take turns putting on the same basket.',
      );
    } else if (v.eventType == EventType.flex) {
      final DateTime? end = v.activeEvent?.endDateTime;
      return WhatNowContainer(
        bgColor: kLightPurpleC,
        header: 'Flex Start',
        content:
            'When the event starts, you can start the round and enter score.\n'
            '${end == null ? '' : 'Rounds can be started until ${FlexWindowFormat.dateTime(end)}.\n'}'
            'The score from other players will appear when they start their rounds.\n'
            'Follow instructions from the organizer.',
      );
    } else {
      return const WhatNowContainer(
        bgColor: kLightPurpleC,
        header: 'Match Setup',
        content:
            'When the event starts, the TD will assign everyone to matches.\n'
            'Players in a match putt head-to-head on the same basket.\n'
            'Follow instructions from the TD.',
      );
    }
  }
}
