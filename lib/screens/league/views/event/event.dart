import 'package:dgputt/components/default_dialog.dart';
import 'package:dgputt/components/offline_banner.dart';
import 'package:dgputt/components/venue_map_screen.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/services/google_maps_key.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/screens/league/components/league_loading.dart';
import 'package:dgputt/screens/league/views/event/components/action_buttons.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/td_tools_entrance.dart';
import 'package:dgputt/screens/league/views/event/views/messages/event_messages_page.dart';
import 'package:dgputt/screens/league/views/event/views/about/event_about_page.dart';
import 'package:dgputt/screens/league/views/event/views/registration/registration_view.dart';
import 'package:dgputt/screens/league/views/event/views/results/results_view.dart';
import 'package:dgputt/screens/league/views/event/cornhole/components/results/cornhole_results_view.dart';
import 'package:dgputt/screens/league/views/event/views/bracket/bracket_view.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/providers/profile_provider.dart';
import 'package:dgputt/screens/league/views/event/components/share/league_event_card_dialog.dart';
import 'package:dgputt/screens/league/views/event/components/share/league_event_share.dart';
import 'package:dgputt/services/countries/countries.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/screens/league/views/event/views/registration/components/division_selection_dialog.dart';
import 'package:dgputt/screens/league/views/event/views/registration/components/join_group_view.dart';

class NewEvent extends StatefulWidget {
  const NewEvent({super.key});

  @override
  State<NewEvent> createState() => _NewEventState();
}

class _NewEventState extends State<NewEvent> {
  late LeagueEventProvider leagueEventProvider;
  late ActiveLeagueProvider activeLeagueProvider;

  @override
  void initState() {
    leagueEventProvider = Provider.of<LeagueEventProvider>(
      context,
      listen: false,
    );
    activeLeagueProvider = Provider.of<ActiveLeagueProvider>(
      context,
      listen: false,
    );
    super.initState();
  }

  @override
  void dispose() {
    leagueEventProvider.stopListeningToEventChanges();
    leagueEventProvider.currentPlayerRound = 0;
    super.dispose();
  }

  // lib/screens/league/views/event/new_event.dart

  @override
  Widget build(BuildContext context) {
    return Consumer<LeagueEventProvider>(
      builder: (context, value, _) {
        final league = Provider.of<ActiveLeagueProvider>(context);
        final bool isAdmin = league.isAdmin;
        final bool usePin = league.activeLeague?.usePin ?? false;

        // Defensive fallbacks
        final settings = Provider.of<SettingsProvider>(context);
        final int r = value.rounds;
        final int players = value.players.length;
        final List<int> roundsDescending = List<int>.generate(
          r,
          (index) => r - index,
        );
        final bool isCornhole = value.eventFormat == EventFormat.cornhole;
        final bool isBracket = value.eventType == EventType.bracket;

        // Single-round policy: ALL formats show only one tab (Scores)
        final bool isSingleRound = r <= 1;

        List<Tab> buildTabs() {
          if (isBracket) {
            return const <Tab>[Tab(text: 'Bracket')];
          }
          // Always use Table + rounds for cornhole, even if single round
          if (value.eventFormat == EventFormat.cornhole) {
            return <Tab>[
              const Tab(text: 'Table'),
              for (final round in roundsDescending) Tab(text: 'R$round'),
            ];
          }

          if (isSingleRound) {
            return const [Tab(text: 'Table')];
          }
          return <Tab>[
            const Tab(text: 'Table'),
            for (final round in roundsDescending) Tab(text: 'R$round'),
          ];
        }

        int computeInitialIndex() {
          if (value.eventType == EventType.flex) {
            final int roundNumber = value.currentPlayerRound;
            if (roundNumber <= 0) return 0;
            final int pos = roundsDescending.indexOf(roundNumber);
            // +1 because Totals tab at index 0 when multiple tabs exist
            return pos == -1 ? 0 : pos + 1;
          }
          if (value.finished || r <= 1) return 0;
          return roundsDescending.isEmpty ? 0 : 1; // start on current round
        }

        final List<Tab> eventTabs = buildTabs();
        final int tabCount = eventTabs.length;
        final int initialIndex = computeInitialIndex().clamp(0, tabCount - 1);
        final bool hasStarted = value.started || value.finished;
        final bool showTabs =
            !isBracket && hasStarted && value.players.isNotEmpty;
        final bool suppressPlayerSummaryForBracketResults =
            isBracket && hasStarted;
        final bool showPlayerSummary =
            !showTabs && players > 0 && !suppressPlayerSummaryForBracketResults;
        final bool showPreRegistrationSpacing = !hasStarted;
        final bool hasResults =
            (value.started && value.players.isNotEmpty) || value.finished;
        final Widget activeView = isBracket
            ? (hasStarted ? const BracketView() : const RegistrationView())
            : hasResults
            ? (isCornhole ? const CornholeResultsView() : const ResultsView())
            : const RegistrationView();

        final String? distanceLabel = _resolveCornholeDistanceLabel(
          value,
          settings,
        );

        return value.isLoading
            ? const LeagueLoading()
            : DefaultTabController(
                key: ValueKey<int>(tabCount),
                length: tabCount,
                initialIndex: initialIndex,
                child: Scaffold(
                  floatingActionButton: isAdmin
                      ? const TdToolsEntrance()
                      : const SizedBox.shrink(),
                  appBar: AppBar(
                    title: isCornhole
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AppText.heading2(
                                value.activeEvent!.title!,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (distanceLabel != null)
                                Text(
                                  distanceLabel,
                                  style: context.appText.bodySmall
                                      .copyWith(fontWeight: FontWeight.bold)
                                      .copyWith(
                                        color: context.appColors.secondary,
                                      ),
                                ),
                            ],
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  FittedBox(
                                    child: AppText.heading2(
                                      value.activeEvent!.title!,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (distanceLabel != null) ...[
                                    const HorizontalGap.small(),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: context.appColors.secondary
                                            .withValues(alpha: 0.18),
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.straighten,
                                            size: 16,
                                            color: context.appColors.secondary,
                                          ),
                                          const HorizontalGap.tiny(),
                                          Text(
                                            distanceLabel,
                                            style: context.appText.bodySmall
                                                .copyWith(
                                                  fontWeight: FontWeight.bold,
                                                )
                                                .copyWith(
                                                  color: context
                                                      .appColors
                                                      .secondary,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              if (value.activeEvent!.finished!)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 4,
                                  ),
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(16),
                                    color: context.appColors.successMutedStrong,
                                  ),
                                  child: AppText.bodySmall(
                                    'Finished',
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                            ],
                          ),
                    actions: _buildAppBarActions(context, value),
                  ),
                  body: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8.0,
                      vertical: 4,
                    ),
                    child: Column(
                      children: [
                        const OfflineBanner(),
                        ActionButtons(isAdmin: isAdmin, usePin: usePin),
                        const VerticalGap.small(),
                        if (showTabs)
                          TabBar(
                            enableFeedback: true,
                            indicatorWeight: 4,
                            indicatorColor: context.appColors.secondary,
                            unselectedLabelStyle: context.appText.body,
                            labelColor: context.appColors.textPrimary,
                            labelStyle: context.appText.body.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                            splashBorderRadius: BorderRadius.circular(50),
                            splashFactory: NoSplash.splashFactory,
                            isScrollable: eventTabs.length > 4,
                            tabs: eventTabs,
                          )
                        else if (showPlayerSummary)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (value.limit != 9999999)
                                RichText(
                                  text: TextSpan(
                                    children: [
                                      TextSpan(
                                        text: '$players',
                                        style: context.appText.bodySmall
                                            .copyWith(
                                              fontWeight: FontWeight.bold,
                                            ),
                                      ),
                                      TextSpan(
                                        text: ' of ',
                                        style: context.appText.bodySmall,
                                      ),
                                      TextSpan(
                                        text: '${value.limit}',
                                        style: context.appText.bodySmall
                                            .copyWith(
                                              fontWeight: FontWeight.bold,
                                            ),
                                      ),
                                    ],
                                  ),
                                )
                              else
                                AppText.body(
                                  '$players',
                                  fontWeight: FontWeight.bold,
                                ),
                              const VerticalDivider(width: 4),
                              AppText.body(
                                players == 1 ? 'Player' : 'Players',
                                fontWeight: FontWeight.bold,
                              ),
                            ],
                          ),
                        if (showPreRegistrationSpacing)
                          const VerticalGap.small(),
                        Expanded(child: activeView),
                      ],
                    ),
                  ),
                ),
              );
      },
    );
  }

  /// The player's own result card for a finished event, reachable any time
  /// from the menu once the event is done.
  Future<void> _showResultCard(
    BuildContext context,
    LeagueEventProvider value,
  ) async {
    final SettingsProvider settings = context.read<SettingsProvider>();
    final String? country = context.read<ProfileProvider>().country;
    final LeagueEventCardData? card = value.buildCardForCurrentUser(
      distanceLabels: settings.dst,
      flag: getCountryFlag(country ?? ''),
    );

    if (!context.mounted) return;
    if (card == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: AppText.body('No result to share for this event yet.'),
        ),
      );
      return;
    }
    await LeagueEventCardDialog.show(context, card);
  }

  List<Widget> _buildAppBarActions(
    BuildContext context,
    LeagueEventProvider value,
  ) {
    final bool showLeaveEarly =
        value.registered &&
        value.ongoing &&
        value.eventType != EventType.flex &&
        !value.checkedOut;

    final bool showUnregister =
        !value.finished &&
        !value.started &&
        value.regOpen &&
        !value.ongoing &&
        value.registered &&
        (!value.checkedIn || !value.checkIn);

    final String? pairId = value.pairIdForUid(value.uid);
    // A floating team lasts one round and carries no name, so there is nothing
    // for a player to rename, re-divide or leave.
    final bool canEditTeam =
        value.isDoubles &&
        !value.isFloatingTeams &&
        value.registered &&
        !value.finished &&
        pairId != null;

    final int unreadCount = value.unreadMessageCount;

    // Only offer the map when the venue carries coordinates. Older events may
    // hold a location name that was never resolved to a point.
    final bool hasMappableVenue =
        value.activeEvent?.locationData?.hasCoordinates ?? false;

    return [
      PopupMenuButton<String>(
        icon: Stack(
          clipBehavior: Clip.none,
          children: [
            const Icon(Icons.menu),
            if (unreadCount > 0)
              Positioned(
                right: -6,
                top: -6,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: context.appColors.error,
                    shape: BoxShape.circle,
                  ),
                  constraints: const BoxConstraints(
                    minWidth: 18,
                    minHeight: 18,
                  ),
                  child: Text(
                    unreadCount > 9 ? '9+' : '$unreadCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
          ],
        ),
        onSelected: (action) async {
          if (action == 'share') {
            await _showResultCard(context, value);
          } else if (action == 'about') {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => EventAboutPage(
                  event:
                      value.activeEvent ??
                      LeagueEvent(
                        title: 'Event',
                        playerMode: value.playerMode,
                        doublesPairingMode: value.doublesPairingMode,
                      ),
                  eventType: value.eventType,
                  eventFormat: value.eventFormat,
                ),
              ),
            );
          } else if (action == 'venue') {
            final venue = value.activeEvent?.locationData;
            if (venue == null || !venue.hasCoordinates) return;
            // iOS needs the Maps SDK key before the first map view is built.
            final keyReady = await ensureGoogleMapsApiKey();
            if (!context.mounted || !keyReady) return;
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => VenueMapScreen(
                  location: venue,
                  eventTitle: value.activeEvent?.title ?? 'Event',
                ),
              ),
            );
          } else if (action == 'messages') {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const EventMessagesPage()),
            );
          } else if (action == 'leave_early') {
            showDefaultDialog(
              context: context,
              title: 'Leave event early?',
              content: const Text(
                "Leaving early tells the TD you're done putting for today.\n\n"
                "• You won't be scheduled for the next rounds.\n"
                '• Scores you have entered so far stay in the results.',
              ),
              actions: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppButton.ghost(
                      onPressed: () => Navigator.pop(context),
                      label: 'Cancel',
                    ),
                    const VerticalGap.small(),
                    AppButton.destructive(
                      onPressed: () {
                        value.playerCheckInOut();
                        Navigator.pop(context);
                      },
                      label: 'Leave Early',
                    ),
                  ],
                ),
              ],
            );
          } else if (action == 'edit_division') {
            String? initialDivision;
            final String? uid = value.uid;
            if (uid != null) {
              final match = value.players.where((p) => p.uid == uid);
              if (match.isNotEmpty) initialDivision = match.first.division;
            }
            final String? newDiv = await pickDivisionForEvent(
              context: context,
              provider: value,
              initialDivision: initialDivision,
            );
            if (newDiv != null && uid != null) {
              await value.setPlayerDivision(uid, newDiv);
            }
          } else if (action == 'edit_group') {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const JoinGroupView()),
            );
          } else if (action == 'edit_team') {
            _showEditTeamDialog(context, value, pairId!);
          } else if (action == 'unregister') {
            showDefaultDialog(
              context: context,
              title: 'Are you sure you want to Unregister?',
              content: const Text(
                'You will be removed from this event and will need to register again if you wish to participate.',
              ),
              actions: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppButton.ghost(
                      onPressed: () => Navigator.pop(context),
                      label: 'Cancel',
                    ),
                    const VerticalGap.small(),
                    AppButton.destructive(
                      onPressed: () {
                        value.unregisterFromEvent(value.uid!);
                        Navigator.pop(context);
                      },
                      label: 'Unregister',
                    ),
                  ],
                ),
              ],
            );
          }
        },
        itemBuilder: (context) => [
          if (value.finished)
            PopupMenuItem<String>(
              value: 'share',
              child: Row(
                children: [
                  Icon(
                    Icons.emoji_events,
                    color: context.appColors.textPrimary,
                  ),
                  const HorizontalGap.small(),
                  AppText.body('Share'),
                ],
              ),
            ),
          if (value.divisionsEnabled &&
              value.registered &&
              !value.finished &&
              !value.isDoubles)
            PopupMenuItem<String>(
              value: 'edit_division',
              child: Row(
                children: [
                  Icon(
                    Icons.category_outlined,
                    color: context.appColors.textPrimary,
                  ),
                  const HorizontalGap.small(),
                  AppText.body('Edit division'),
                ],
              ),
            ),
          if (value.eventType == EventType.flex &&
              value.activeEvent?.allowsGrouping == true &&
              value.uid != null &&
              value.isPlayerInGroup(
                value.uid!,
                roundIndex: value.currentPlayerRound - 1,
              ))
            PopupMenuItem<String>(
              value: 'edit_group',
              child: Row(
                children: [
                  Icon(Icons.group, color: context.appColors.textPrimary),
                  const HorizontalGap.small(),
                  AppText.body('Edit group'),
                ],
              ),
            ),
          PopupMenuItem<String>(
            value: 'messages',
            child: Row(
              children: [
                Icon(Icons.mail_outline, color: context.appColors.textPrimary),
                const HorizontalGap.small(),
                AppText.body('Messages'),
                if (unreadCount > 0) ...[
                  const HorizontalGap.small(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: context.appColors.error,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$unreadCount',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (canEditTeam)
            PopupMenuItem<String>(
              value: 'edit_team',
              child: Row(
                children: [
                  Icon(Icons.group, color: context.appColors.textPrimary),
                  const HorizontalGap.small(),
                  AppText.body('Edit team'),
                ],
              ),
            ),
          if (showUnregister)
            PopupMenuItem<String>(
              value: 'unregister',
              child: Row(
                children: [
                  Icon(Icons.person_remove, color: context.appColors.error),
                  const HorizontalGap.small(),
                  AppText.body('Unregister', color: context.appColors.error),
                ],
              ),
            ),
          if (hasMappableVenue)
            PopupMenuItem<String>(
              value: 'venue',
              child: Row(
                children: [
                  Icon(
                    Icons.location_on_outlined,
                    color: context.appColors.textPrimary,
                  ),
                  const HorizontalGap.small(),
                  AppText.body('Venue'),
                ],
              ),
            ),
          PopupMenuItem<String>(
            value: 'about',
            child: Row(
              children: [
                Icon(Icons.info_outline, color: context.appColors.textPrimary),
                const HorizontalGap.small(),
                AppText.body('About'),
              ],
            ),
          ),
          if (showLeaveEarly)
            PopupMenuItem<String>(
              value: 'leave_early',
              child: Row(
                children: [
                  Icon(Icons.exit_to_app, color: context.appColors.error),
                  const HorizontalGap.small(),
                  AppText.body('Leave Early', color: context.appColors.error),
                ],
              ),
            ),
        ],
      ),
    ];
  }

  void _showEditTeamDialog(
    BuildContext context,
    LeagueEventProvider value,
    String pairId,
  ) {
    final TextEditingController controller = TextEditingController(
      text: value.pairNameForId(pairId),
    );
    String selectedDivision = value.pairDivisionForId(pairId) ?? '';
    if (selectedDivision.isNotEmpty &&
        !value.divisions.contains(selectedDivision)) {
      selectedDivision = '';
    }
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setState) => AlertDialog(
          title: const Text('Edit team'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                maxLength: 14,
                decoration: const InputDecoration(
                  hintText: 'Default: both player names',
                ),
              ),
              if (value.divisionsEnabled) ...[
                const VerticalGap.small(),
                DropdownButtonFormField<String>(
                  initialValue: selectedDivision.isNotEmpty
                      ? selectedDivision
                      : '',
                  decoration: const InputDecoration(labelText: 'Division'),
                  items: [
                    DropdownMenuItem(
                      value: '',
                      child: AppText.bodySmall(
                        'None',
                        color: dialogCtx.appColors.textMuted,
                      ),
                    ),
                    ...value.divisions.map(
                      (code) => DropdownMenuItem(
                        value: code,
                        child: AppText.bodySmall(
                          code,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (val) {
                    setState(() {
                      selectedDivision = val ?? '';
                    });
                  },
                ),
              ],
            ],
          ),
          actions: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppButton.ghost(
                  onPressed: () => Navigator.of(dialogCtx).pop(),
                  label: 'Cancel',
                ),
                const VerticalGap.small(),
                AppButton.ghost(
                  onPressed: () => controller.clear(),
                  label: 'Use player names',
                ),
                const VerticalGap.small(),
                AppButton.ghost(
                  onPressed: () async {
                    final String? uid = value.uid;
                    if (uid == null) return;
                    final result = await value.clearPairForUid(uid);
                    if (result == TeamClearResult.blockedScoringStarted) {
                      if (!dialogCtx.mounted) return;
                      ScaffoldMessenger.of(dialogCtx).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Scoring has started. Teams cannot be deleted now.',
                          ),
                        ),
                      );
                      return;
                    }
                    if (dialogCtx.mounted) {
                      Navigator.of(dialogCtx).pop();
                    }
                  },
                  label: 'Leave team',
                ),
                const VerticalGap.small(),
                AppButton.primary(
                  onPressed: () async {
                    await value.setPairName(
                      pairId: pairId,
                      name: controller.text,
                    );
                    if (value.divisionsEnabled) {
                      await value.setPairDivision(
                        pairId: pairId,
                        division: selectedDivision.isEmpty
                            ? null
                            : selectedDivision,
                      );
                    }
                    if (dialogCtx.mounted) {
                      Navigator.of(dialogCtx).pop();
                    }
                  },
                  label: 'Save',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String? _resolveCornholeDistanceLabel(
    LeagueEventProvider value,
    SettingsProvider settings,
  ) {
    if (value.eventFormat != EventFormat.cornhole) {
      return null;
    }
    final List<String> distances = settings.dst;
    // The round being played, or the newest one between rounds.
    final int dstValue = value.dstIndexForRound(
      value.currentRound > 0 ? value.currentRound - 1 : value.newestRoundIndex,
    );
    final bool dstInRange = dstValue >= 0 && dstValue < distances.length;
    if (!dstInRange) return null;
    return distances[dstValue];
  }
}
