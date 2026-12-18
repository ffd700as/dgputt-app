import 'dart:io';

import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/single_event_models.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/utils/distance_format.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dgputt/utils/flex_window_format.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

String eventGameLabel(EventFormat? format) {
  switch (format) {
    case EventFormat.cornhole:
      return 'Cornhole';
    case EventFormat.stations:
      return 'Stations';
    case EventFormat.stormputt:
    case null:
      return 'StormPutt';
  }
}

String eventCompetitionLabel(EventType type, PlayerMode playerMode) {
  final String suffix = playerMode == PlayerMode.doubles ? ' doubles' : '';
  switch (type) {
    case EventType.flex:
      return 'Flex$suffix';
    case EventType.team:
      return 'Team$suffix';
    case EventType.bracket:
      return 'Bracket$suffix';
    case EventType.classic:
      return 'Classic$suffix';
  }
}

/// Competition mode and game in one line, e.g. "Flex doubles StormPutt".
String eventModeLabel(SingleEventInstance event) {
  return '${eventCompetitionLabel(event.eventType, event.playerMode)} '
      '${eventGameLabel(event.format)}';
}

Color eventFormatColor(BuildContext context, EventFormat? format) {
  switch (format) {
    case EventFormat.cornhole:
      return context.gameColors.cornhole;
    case EventFormat.stations:
      return context.appColors.ctaPrimary;
    case EventFormat.stormputt:
    case null:
      return context.gameColors.stormputt;
  }
}

/// "18:00 · Slåtthaug · 3.1 km" - the supporting line under an event title.
String eventDetailLine(
  BuildContext context,
  SingleEventInstance event,
  double? distanceMeters,
) {
  final bool isMeter = context.read<SettingsProvider>().units == 'Meter';
  final DateTime? date = event.parsedDate;
  final String? location = event.location?.trim();

  return <String>[
    if (date != null) _eventWhen(date, event.parsedEndDate),
    // Events stored with the old 'Remote' wording still read as Online.
    if (event.isOnline)
      'Online'
    else if (location != null && location.isNotEmpty)
      location,
    if (distanceMeters != null)
      formatDistanceMeters(distanceMeters, isMeter: isMeter),
  ].join(' · ');
}

/// The time part of the detail line. A Flex event with an end shows its
/// window, or the time left while it runs.
String _eventWhen(DateTime start, DateTime? end) {
  if (end == null) return formatEventTime(start);
  final DateTime now = DateTime.now();
  if (!now.isBefore(start) && now.isBefore(end)) {
    return FlexWindowFormat.endsIn(end, now);
  }
  return FlexWindowFormat.window(start, end);
}

String formatEventTime(DateTime date) {
  final bool isUs = Platform.localeName.endsWith('US');
  return isUs
      ? DateFormat('h:mm a').format(date)
      : DateFormat('HH:mm').format(date);
}

/// Month / day / weekday stack used on the left of an event row.
class EventDateBlock extends StatelessWidget {
  const EventDateBlock({super.key, required this.date, this.caption});

  final DateTime? date;

  /// Replaces the weekday, as "ENDS" on a Flex event shown by its end, so
  /// the date is not read as the start.
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final DateTime? value = date;

    if (value == null) {
      return SizedBox(
        width: 42,
        child: Icon(Icons.event, color: colors.textMuted, size: 22),
      );
    }

    return SizedBox(
      width: 42,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AppText.label(
            DateFormat('MMM').format(value).toUpperCase(),
            color: colors.textMuted,
            fontWeight: FontWeight.bold,
            maxLines: 1,
          ),
          AppText.body(
            DateFormat('d').format(value),
            fontWeight: FontWeight.bold,
            maxLines: 1,
          ),
          AppText.label(
            caption ?? DateFormat('E').format(value),
            color: colors.textMuted,
            fontWeight: caption == null ? null : FontWeight.bold,
            maxLines: 1,
          ),
        ],
      ),
    );
  }
}

/// Competition mode and game, marked with the game's colour dot.
class EventModeChip extends StatelessWidget {
  const EventModeChip({super.key, required this.event});

  final SingleEventInstance event;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            color: eventFormatColor(context, event.format),
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: AppText.label(
            eventModeLabel(event),
            fontWeight: FontWeight.w600,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

/// Registered players, optionally with the event limit.
class EventPlayerCount extends StatelessWidget {
  const EventPlayerCount({super.key, required this.count, this.limit});

  final int? count;
  final int? limit;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final int registered = count ?? 0;
    final int? cap = (limit != null && limit! < 9999999) ? limit : null;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.group, size: 16, color: colors.textMuted),
        const SizedBox(width: 4),
        AppText.label(
          cap == null ? '$registered' : '$registered/$cap',
          color: colors.textMuted,
          fontWeight: FontWeight.w600,
          maxLines: 1,
        ),
      ],
    );
  }
}
