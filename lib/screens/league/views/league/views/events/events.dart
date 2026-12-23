import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/screens/compete/events/components/single_event_row.dart';
import 'package:dgputt/screens/league/views/event/event.dart';
import 'package:dgputt/screens/league/views/league/components/create_event.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';

class Events extends StatelessWidget {
  const Events({super.key});

  @override
  Widget build(BuildContext context) {
    final bool isAdmin = context.select<ActiveLeagueProvider, bool>(
      (p) => p.isAdmin,
    );
    if (!isAdmin) return _buildEvents(context);

    final EdgeInsets page = context.appDimensions.paddingPage;
    return Column(
      children: [
        Expanded(child: _buildEvents(context)),
        // Kept outside the scroll view so it is always reachable.
        SafeArea(
          top: false,
          child: Padding(
            padding: page.copyWith(top: 8, bottom: 8),
            child: const CreateEvent(),
          ),
        ),
      ],
    );
  }

  Widget _buildEvents(BuildContext context) {
    final leagueProvider = context.watch<ActiveLeagueProvider>();
    final eventProvider = context.watch<LeagueEventProvider>();

    // Drawn from each event's short summary, not the events themselves. The
    // cards need a name, a date, a format and a headcount; reading the events
    // would pull every roster, match and score in the league to get them.
    final List<LeagueEvent>? summaries = leagueProvider.eventSummaries;
    if (summaries == null) {
      return const Center(child: CircularProgressIndicator.adaptive());
    }
    // A load that failed is not a league with no events, and saying "No events
    // yet" for one is how a denied read spent an afternoon looking like
    // missing data.
    if (leagueProvider.eventSummariesFailed) {
      return Center(
        child: Padding(
          padding: context.appDimensions.paddingPage,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppText.body(
                "Could not load this league's events.",
                textAlign: TextAlign.center,
              ),
              const VerticalGap.small(),
              AppButton.secondary(
                label: 'Try again',
                onPressed: () => leagueProvider.refreshLeagueData(true),
              ),
            ],
          ),
        ),
      );
    }
    if (summaries.isEmpty) {
      return const Center(child: Text("No events yet!"));
    }
    final List<LeagueEvent> events = summaries;

    // 1) Sort events by the date they are listed by: a Flex event with an
    //    end time sorts by its end once it has started.
    final DateTime listNow = DateTime.now();
    DateTime listDateOf(LeagueEvent e) => e.listDate(listNow) ?? DateTime(0);
    final sortedEvents = List<LeagueEvent>.from(events)
      ..sort((a, b) => listDateOf(a).compareTo(listDateOf(b)));

    // 2) Categorize events
    final finishedEvents = <LeagueEvent>[];
    final ongoingEvents = <LeagueEvent>[];
    final upcomingEvents = <LeagueEvent>[];

    for (final e in sortedEvents) {
      if (e.finished == true) {
        finishedEvents.add(e);
      } else if ((e.currentRound ?? 0) > 0) {
        // Not finished, already started => truly ongoing
        ongoingEvents.add(e);
      } else {
        // Not finished, hasn't started => upcoming
        upcomingEvents.add(e);
      }
    }

    // (NEW) Create a list for incomplete events.
    final incompleteEvents = <LeagueEvent>[];
    final DateTime today = DateUtils.dateOnly(listNow);

    // Move anything from before today from 'upcoming' -> 'incomplete'
    upcomingEvents.removeWhere((evt) {
      if (listDateOf(evt).isBefore(today)) {
        incompleteEvents.add(evt);
        return true; // remove it from 'upcoming'
      }
      return false; // keep in upcoming
    });

    // 3) Single out the earliest upcoming event (the first one in upcomingEvents)
    //    and treat it like an 'ongoing' event so it can share the same style.
    LeagueEvent? nextEventCard;
    if (ongoingEvents.isEmpty && upcomingEvents.isNotEmpty) {
      nextEventCard = upcomingEvents.removeAt(0);
    }

    // 4) Decide on a header label for the ongoing section
    //    If there's exactly one event and it's not started, call it "Next Event"
    //    Otherwise call it "Ongoing Events"
    String? ongoingHeaderLabel;
    if (ongoingEvents.isNotEmpty) {
      final firstOngoing = ongoingEvents.first;
      final isTrulyOngoing = (firstOngoing.currentRound ?? 0) > 0;
      ongoingHeaderLabel = (ongoingEvents.length == 1 && !isTrulyOngoing)
          ? "Next Event"
          : "Ongoing Event";
    } else if (nextEventCard != null) {
      ongoingHeaderLabel = "Next Event";
    }

    // Season partition for expansion: events not in active season go to pastSeasons bucket
    final String? activeSeasonId = leagueProvider.activeLeague?.activeSeasonId;
    final List<LeagueEvent> pastSeasonEvents = [];
    void partitionBySeason(List<LeagueEvent> source) {
      source.removeWhere((evt) {
        final sid = evt.seasonId;
        final bool isPastSeason =
            activeSeasonId != null && sid != null && sid != activeSeasonId;
        if (isPastSeason) {
          pastSeasonEvents.add(evt);
          return true;
        }
        return false;
      });
    }

    partitionBySeason(ongoingEvents);
    partitionBySeason(upcomingEvents);
    partitionBySeason(finishedEvents);
    partitionBySeason(incompleteEvents);

    // Re-evaluate next event after season partition if we still have none
    if (nextEventCard == null && ongoingEvents.isEmpty) {
      if (upcomingEvents.isNotEmpty) {
        nextEventCard = upcomingEvents.removeAt(0);
      }
    }
    if (nextEventCard?.finished == true) {
      nextEventCard = null;
    }

    // Nothing on and nothing coming: the event held last, from an earlier
    // season if need be, so there is always one to see. It stays in its
    // section below too.
    LeagueEvent? latestEvent;
    if (nextEventCard == null && ongoingEvents.isEmpty) {
      latestEvent =
          sortedEvents.where((e) => e.finished == true).lastOrNull ??
          sortedEvents.last;
    }

    // One section per season outside the active one, newest season first.
    final List<_SeasonGroup> seasonGroups = _groupBySeason(
      pastSeasonEvents,
      leagueProvider.activeLeague?.seasons ?? const <LeagueSeason>[],
    );

    // 5) Build the UI
    Future<void> openEvent(LeagueEvent evt) async {
      eventProvider.setActiveEvent(evt, leagueProvider.leagueRef!, context);
      final ActiveLeagueProvider activeLeague = context
          .read<ActiveLeagueProvider>();
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const NewEvent()),
      );
      activeLeague.refreshLeagueData(true);
    }

    final double spacing = context.appSpacing.verticalSm;

    Widget eventRow(
      LeagueEvent evt, {
      SingleEventRowStyle style = SingleEventRowStyle.plain,
    }) {
      return SingleEventRow(
        event: evt.toSingleEventInstance(),
        style: style,
        showActions: false,
        onTap: () => openEvent(evt),
      );
    }

    List<Widget> eventList(List<LeagueEvent> evts) {
      return List<Widget>.generate(evts.length, (index) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: index == evts.length - 1 ? 0 : spacing,
          ),
          child: eventRow(evts[index]),
        );
      });
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Next Event (only when there are no ongoing events)
          if (nextEventCard != null && ongoingEvents.isEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6.0, horizontal: 8),
              child: AppText.bodySmall(
                'Next Event',
                fontWeight: FontWeight.bold,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: eventRow(
                nextEventCard,
                style: SingleEventRowStyle.followed,
              ),
            ),
          ],

          if (latestEvent != null) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6.0, horizontal: 8),
              child: AppText.bodySmall(
                'Latest Event',
                fontWeight: FontWeight.bold,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: eventRow(latestEvent),
            ),
          ],

          // Ongoing events (if any)
          if (ongoingEvents.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6.0, horizontal: 8),
              child: AppText.bodySmall(
                ongoingHeaderLabel ?? 'Current Event',
                fontWeight: FontWeight.bold,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Column(
                children: List<Widget>.generate(ongoingEvents.length, (index) {
                  return Padding(
                    padding: EdgeInsets.only(
                      bottom: index == ongoingEvents.length - 1 ? 0 : spacing,
                    ),
                    child: eventRow(
                      ongoingEvents[index],
                      style: ongoingHeaderLabel == 'Next Event'
                          ? SingleEventRowStyle.followed
                          : SingleEventRowStyle.plain,
                    ),
                  );
                }),
              ),
            ),
          ],
          if (upcomingEvents.isNotEmpty)
            _buildExpansion(
              context: context,
              title: 'Upcoming Events',
              child: Column(children: eventList(upcomingEvents)),
            ),
          if (finishedEvents.isNotEmpty)
            _buildExpansion(
              context: context,
              title: 'Finished Events',
              child: Column(
                children: eventList(finishedEvents.reversed.toList()),
              ),
            ),
          if (incompleteEvents.isNotEmpty)
            _buildExpansion(
              context: context,
              title: 'Incomplete Events',
              child: Column(children: eventList(incompleteEvents)),
            ),
          if (seasonGroups.isNotEmpty)
            Card(
              margin: const EdgeInsets.all(12),
              elevation: 1,
              clipBehavior: Clip.antiAlias,
              child: ExpansionTile(
                title: AppText.body(
                  'Past seasons',
                  fontWeight: FontWeight.bold,
                ),
                // The seasons sit flush inside the card rather than as cards
                // of their own, so each keeps the full width of the section.
                children: [
                  for (final _SeasonGroup group in seasonGroups)
                    ExpansionTile(
                      shape: const Border(),
                      collapsedShape: const Border(),
                      title: AppText.body(group.title),
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(8),
                          child: Column(children: eventList(group.events)),
                        ),
                      ],
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// [events] split by season, each season's events newest first, and the
  /// seasons ordered by their newest event, latest season on top.
  ///
  /// A season id the league no longer lists still gets its own section, so
  /// no event drops out of the list.
  static List<_SeasonGroup> _groupBySeason(
    List<LeagueEvent> events,
    List<LeagueSeason> seasons,
  ) {
    final Map<String, List<LeagueEvent>> bySeason =
        <String, List<LeagueEvent>>{};
    for (final LeagueEvent event in events) {
      bySeason.putIfAbsent(event.seasonId ?? '', () => []).add(event);
    }

    final DateTime now = DateTime.now();
    DateTime dateOf(LeagueEvent e) => e.listDate(now) ?? DateTime(0);

    final List<_SeasonGroup> groups = <_SeasonGroup>[];
    for (final MapEntry<String, List<LeagueEvent>> entry in bySeason.entries) {
      String title = 'Unnamed season';
      for (final LeagueSeason season in seasons) {
        if (season.id == entry.key && season.title.trim().isNotEmpty) {
          title = season.title.trim();
        }
      }
      final List<LeagueEvent> sorted = List<LeagueEvent>.of(entry.value)
        ..sort((a, b) => dateOf(b).compareTo(dateOf(a)));
      groups.add(_SeasonGroup(title: title, events: sorted));
    }
    groups.sort(
      (a, b) => dateOf(b.events.first).compareTo(dateOf(a.events.first)),
    );
    return groups;
  }

  Widget _buildExpansion({
    required BuildContext context,
    required String title,
    required Widget child,
    bool initiallyExpanded = false,
  }) {
    return Card(
      margin: const EdgeInsets.all(12),
      elevation: 1,
      child: ExpansionTile(
        initiallyExpanded: initiallyExpanded,
        title: AppText.body(title, fontWeight: FontWeight.bold),
        children: [Padding(padding: const EdgeInsets.all(8), child: child)],
      ),
    );
  }
}

/// The events of one season, for its own section on the Events tab.
class _SeasonGroup {
  const _SeasonGroup({required this.title, required this.events});

  final String title;
  final List<LeagueEvent> events;
}
