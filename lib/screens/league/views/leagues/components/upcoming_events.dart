import 'dart:async';

import 'package:dgputt/components/loading_dialog.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/section_header.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/providers/league/leagues_provider.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/screens/compete/events/components/single_event_row.dart';
import 'package:dgputt/screens/league/views/leagues/components/upcoming_event_action_button.dart';
import 'package:dgputt/screens/league/views/event/event.dart';
import 'package:dgputt/screens/league/views/league/league.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The next event of every followed league, soonest first.
///
/// Reads the `nextEvent` cached on each league in `_leaguesData`, so no event
/// lists have to be loaded to build this section.
class UpcomingEvents extends StatelessWidget {
  const UpcomingEvents({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<LeaguesProvider>(
      builder: (context, provider, _) {
        final double spacing = context.appSpacing.verticalSm;
        final List<UpcomingLeagueEvent> upcoming =
            provider.upcomingFollowedEvents;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionHeader(title: 'League events', icon: Icons.event),
            const VerticalGap.small(),
            if (upcoming.isEmpty)
              AppText.body('Events from the leagues you follow show up here.')
            else
              for (final UpcomingLeagueEvent item in upcoming)
                Padding(
                  padding: EdgeInsets.only(bottom: spacing),
                  child: SingleEventRow(
                    event: item.event,
                    style: SingleEventRowStyle.followed,
                    overline: item.league.title,
                    showActions: false,
                    onTap: () => _openUpcomingEvent(context, item),
                    trailing: UpcomingEventActionButton(item: item),
                  ),
                ),
          ],
        );
      },
    );
  }
}

/// Opens the league event behind an upcoming row, inside its league.
///
/// The cached event is only a snapshot, so the league is loaded first and the
/// live event is looked up by id. The league page is pushed under the event,
/// so leaving the event leaves the player where the event lives. Falls back to
/// the league page alone when the event is gone.
Future<void> _openUpcomingEvent(
  BuildContext context,
  UpcomingLeagueEvent item,
) async {
  final activeLeagueProvider = context.read<ActiveLeagueProvider>();
  final eventProvider = context.read<LeagueEventProvider>();
  final NavigatorState navigator = Navigator.of(context);

  showLoadingDialog(
    context: context,
    title: 'Opening event',
    spinnerColor: context.appColors.primary,
  );

  await activeLeagueProvider.setActiveLeague(item.league);

  final DatabaseReference? leagueRef = activeLeagueProvider.leagueRef;
  final List<LeagueEvent> events =
      activeLeagueProvider.eventSummaries ?? const <LeagueEvent>[];
  final int index = events.indexWhere((event) => event.id == item.event.id);

  // Dismiss the loading dialog first, so it can never outlive this flow.
  if (navigator.mounted) navigator.pop();
  if (!context.mounted) return;

  if (index == -1 || leagueRef == null) {
    await navigator.push(MaterialPageRoute(builder: (_) => const League()));
    return;
  }

  await eventProvider.setActiveEvent(events[index], leagueRef, context);

  if (!context.mounted) return;
  // The league goes under the event, so backing out of the event lands inside
  // the league that runs it rather than back on this page.
  unawaited(navigator.push(MaterialPageRoute(builder: (_) => const League())));
  await navigator.push(MaterialPageRoute(builder: (_) => const NewEvent()));

  // The event may have been edited, deleted, or joined while it was open.
  // Refresh just this league, so the page does not flash its loading state.
  if (!context.mounted) return;
  final String? leagueId = item.league.id;
  if (leagueId != null) {
    await context.read<LeaguesProvider>().refreshNextEvent(leagueId);
  }
}
