import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/components/default_dialog.dart';
import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/components/success_snackbar.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/copy_players_from_event.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/edit_event_form.dart';
import 'package:dgputt/screens/league/views/event/views/registration/components/division_selection_dialog.dart';
import 'package:dgputt/services/league/event_notification_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class AddPlayer extends StatefulWidget {
  const AddPlayer({super.key});

  @override
  State<AddPlayer> createState() => _AddPlayerState();
}

class _AddPlayerState extends State<AddPlayer> {
  _AddPlayerMode mode = _AddPlayerMode.realUser;
  String searchWord = '';
  TextEditingController searchController = TextEditingController();
  TextEditingController dummyPlayerController = TextEditingController();
  Timer? _debounce;
  final Set<String> _addingUserIds = <String>{};
  bool _addingDummyPlayer = false;

  /// The running search, held in state rather than started from build.
  ///
  /// Every setState here rebuilds this pane, and a future created inside
  /// build would fire a fresh `searchUsers` call each time: adding one player
  /// costs two more searches, the list blanks back to "Searching..." mid-add,
  /// and a few taps in a row leave the sheet unresponsive behind a queue of
  /// them. Only a new search term replaces this.
  Future<List<dynamic>>? _searchFuture;

  static const Duration _addPlayerTimeout = Duration(seconds: 25);
  static const Duration _searchTimeout = Duration(seconds: 15);

  Future<bool> _joinEventWithFeedback({
    required LeagueEventProvider provider,
    required String userId,
    required bool isDummy,
    required bool addedByAdmin,
    required String successTitle,
    required String successMessage,
    String? division,
  }) async {
    try {
      await provider
          .joinEvent(
            userId,
            addedByAdmin,
            isDummy,
            provider.rounds,
            division: division,
          )
          .timeout(
            _addPlayerTimeout,
            onTimeout: () => throw TimeoutException(
              'Timed out while adding player. Check connection and try again.',
            ),
          );
      if (!mounted) return true;
      showSuccessSnackbar(successTitle, successMessage, context);
      return true;
    } catch (error) {
      if (mounted) {
        showErrorSnackbar('Add player failed', error.toString(), context);
      }
      return false;
    }
  }

  Future<List<dynamic>> searchUsers(String searchTerm) async {
    if (searchTerm.length < 3) {
      return <dynamic>[];
    }

    HttpsCallable callable = FirebaseFunctions.instance.httpsCallable(
      'searchUsers',
    );
    final results = await callable
        .call({'searchTerm': searchTerm})
        .timeout(
          _searchTimeout,
          onTimeout: () => throw TimeoutException(
            'Timed out while searching users. Check connection and try again.',
          ),
        );
    List users = results.data['users'];
    return List.from(users);
  }

  bool isAllreadyAdded(String id) {
    final provider = Provider.of<LeagueEventProvider>(context, listen: false);
    if (provider.players.isEmpty) {
      return false;
    }
    final addedPlayerIds = provider.activeEvent?.players?.keys ?? <String>[];

    return addedPlayerIds.any(
      (addedId) => addedId.toLowerCase() == id.toLowerCase(),
    );
  }

  bool isLimitReached() {
    final provider = Provider.of<LeagueEventProvider>(context, listen: false);
    if (provider.players.isEmpty) {
      return false;
    }
    final int? limit = provider.activeEvent?.limit;
    if (limit == null || limit <= 0) {
      return false;
    }
    final int playerCount =
        provider.activeEvent?.players?.length ?? provider.players.length;
    return playerCount >= limit;
  }

  @override
  void dispose() {
    _debounce?.cancel();
    searchController.dispose();
    dummyPlayerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final toggleHorizontalPadding =
        context.appDimensions.paddingButtonTextCompact.horizontal / 2;
    if (isLimitReached()) {
      return SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.7,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AppText.body('The event is full', fontWeight: FontWeight.bold),
            AppText.bodySmall(
              'The limit of players for this event has been reached.\n'
              'You can change the limit by editing the event.',
            ),
            const VerticalGap.small(),
            AppButton.primary(
              label: 'Edit Event',
              onPressed: () {
                Navigator.of(context).pop();
                showEditEvent(context);
              },
              icon: Icons.edit,
            ),
          ],
        ),
      );
    }
    // Copying a field means copying it from another event in the same league.
    // A standalone single event has no league to copy from, so the mode is not
    // offered there at all.
    final bool canCopyFromEvent = !Provider.of<ActiveLeagueProvider>(
      context,
      listen: false,
    ).isStandaloneSingleEventContext;
    final List<_AddPlayerMode> modes = <_AddPlayerMode>[
      _AddPlayerMode.realUser,
      _AddPlayerMode.dummy,
      if (canCopyFromEvent) _AddPlayerMode.copyFromEvent,
    ];
    if (!modes.contains(mode)) mode = _AddPlayerMode.realUser;

    return Column(
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText.body('Add players', fontWeight: FontWeight.bold),
                const VerticalGap.tiny(),
                LayoutBuilder(
                  builder: (context, constraints) {
                    // Give each mode an equal share of the sheet width and let
                    // the labels scale down inside it, so the toggle can never
                    // grow wider than the card it sits in.
                    final double borderWidth =
                        ToggleButtonsTheme.of(context).borderWidth ?? 1.0;
                    // ToggleButtons draws a border around every segment, so
                    // leave room for those before splitting the width.
                    final double segmentWidth =
                        ((constraints.maxWidth -
                                    borderWidth * (modes.length + 1)) /
                                modes.length)
                            .floorToDouble();
                    return ToggleButtons(
                      constraints: BoxConstraints(
                        minHeight: 44,
                        minWidth: segmentWidth,
                        maxWidth: segmentWidth,
                      ),
                      isSelected: <bool>[
                        for (final _AddPlayerMode m in modes) mode == m,
                      ],
                      onPressed: (index) {
                        setState(() {
                          mode = modes[index];
                        });
                      },
                      children: <Widget>[
                        for (final _AddPlayerMode m in modes)
                          _buildModeLabel(
                            icon: switch (m) {
                              _AddPlayerMode.realUser => Icons.person_search,
                              _AddPlayerMode.dummy => Icons.person_add_disabled,
                              _AddPlayerMode.copyFromEvent =>
                                Icons.content_copy,
                            },
                            label: switch (m) {
                              _AddPlayerMode.realUser => 'dgputt user',
                              _AddPlayerMode.dummy => 'Dummy',
                              _AddPlayerMode.copyFromEvent => 'Copy event',
                            },
                            horizontalPadding: toggleHorizontalPadding,
                          ),
                      ],
                    );
                  },
                ),
                const VerticalGap.tiny(),
                AppText.bodySmall(
                  mode == _AddPlayerMode.realUser
                      ? 'Add a player who has a dgputt account.'
                      : mode == _AddPlayerMode.dummy
                      ? 'Add an empty player with no account.'
                      : 'Copy players from another event in this league.',
                ),
              ],
            ),
          ),
        ),
        const VerticalGap.small(),
        if (mode == _AddPlayerMode.realUser) buildAddRealPlayer(),
        if (mode == _AddPlayerMode.dummy)
          Column(
            children: [
              Row(
                children: [
                  AppText.heading2('Add dummy player'),
                  const VerticalDivider(width: 8),
                  InkWell(
                    onTap: () {
                      showDefaultDialog(
                        context: context,
                        title: 'Dummy Player',
                        content: AppText.bodySmall(
                          'A dummy player is an empty player with no account.\n'
                          'Use this to add a player who does not have a dgputt account.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () {
                              Navigator.of(context).pop();
                            },
                            child: Text(
                              'Got It!',
                              style: context.appText.body
                                  .copyWith(fontWeight: FontWeight.bold)
                                  .copyWith(color: context.appColors.secondary),
                            ),
                          ),
                        ],
                      );
                    },
                    child: const Icon(Icons.info_outline, size: 16),
                  ),
                ],
              ),
              const VerticalGap.small(),
              TextFormField(
                decoration: const InputDecoration(labelText: 'Display Name'),
                controller: dummyPlayerController,
                onChanged: (value) => setState(() {}),
              ),
              const VerticalGap.medium(),
              Consumer<LeagueEventProvider>(
                builder: (context, value, _) {
                  return AppButton.primary(
                    label: _addingDummyPlayer
                        ? 'Adding...'
                        : 'Add Dummy Player',
                    icon: Icons.person_add,
                    isLoading: _addingDummyPlayer,
                    disabled: _addingDummyPlayer,
                    onPressed: () async {
                      final String displayName = dummyPlayerController.text
                          .trim();
                      if (displayName.isEmpty) {
                        showErrorSnackbar(
                          'Missing name',
                          'Enter a display name before adding the dummy player',
                          context,
                        );
                        return;
                      }
                      if (isAllreadyAdded(displayName.toLowerCase())) {
                        showErrorSnackbar(
                          'Already added',
                          'A player with this name is already added to the event',
                          context,
                        );
                        return;
                      }

                      String? division;
                      if (value.divisionsEnabled && !value.isDoubles) {
                        division = await pickDivisionForEvent(
                          context: context,
                          provider: value,
                        );
                        if (division == null) return;
                      }

                      setState(() => _addingDummyPlayer = true);
                      final bool added = await _joinEventWithFeedback(
                        provider: value,
                        userId: displayName,
                        isDummy: true,
                        addedByAdmin: true,
                        division: division,
                        successTitle: 'Dummy player added',
                        successMessage:
                            '$displayName has been added to the Event',
                      );
                      if (!mounted) return;
                      setState(() {
                        _addingDummyPlayer = false;
                        if (added) dummyPlayerController.clear();
                      });
                    },
                  );
                },
              ),
            ],
          ),
        if (mode == _AddPlayerMode.copyFromEvent) const CopyPlayersFromEvent(),
      ],
    );
  }

  Widget _buildModeLabel({
    required IconData icon,
    required String label,
    required double horizontalPadding,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18),
            const HorizontalGap.tiny(),
            Text(label, maxLines: 1, softWrap: false),
          ],
        ),
      ),
    );
  }

  Future<void> _addRealUser(LeagueEventProvider provider, Map user) async {
    final String userId = (user['id'] as String?) ?? '';
    if (userId.isEmpty || _addingUserIds.contains(userId)) return;
    // Read before any await, while the context is still known to be mounted.
    final String? leagueId = context
        .read<ActiveLeagueProvider>()
        .activeLeague
        ?.id;
    final String? eventId = provider.activeEvent?.id;

    String? division;
    if (provider.divisionsEnabled && !provider.isDoubles) {
      division = await pickDivisionForEvent(
        context: context,
        provider: provider,
      );
      if (division == null) return;
    }

    setState(() => _addingUserIds.add(userId));
    final bool added = await _joinEventWithFeedback(
      provider: provider,
      userId: userId,
      isDummy: false,
      addedByAdmin: true,
      division: division,
      successTitle: 'Player added',
      successMessage:
          '${user['displayName'] ?? 'Player'} has been added to the Event',
    );
    if (added) {
      // Fire and forget: the player is already in, and the service swallows
      // its own failures.
      unawaited(
        EventNotificationService.notifyPlayerAdded(
          leagueId: leagueId,
          eventId: eventId,
          playerUid: userId,
        ),
      );
    }
    if (mounted) {
      setState(() => _addingUserIds.remove(userId));
    }
  }

  dynamic showEditEvent(BuildContext context) {
    return bottomSheetScrollcontrolled(
      context: context,
      header: 'Edit Event',
      height: 0.9,
      content: [const EditEventForm()],
    );
  }

  Column buildAddRealPlayer() {
    return Column(
      children: [
        TextField(
          decoration: const InputDecoration(
            filled: true,
            labelText: 'Search for displayname or email',
            prefixIcon: Icon(Icons.search),
          ),
          controller: searchController,
          onChanged: (String val) {
            if (_debounce?.isActive ?? false) _debounce!.cancel();
            _debounce = Timer(const Duration(milliseconds: 500), () {
              if (!mounted) return;
              setState(() {
                searchWord = val;
                _searchFuture = searchUsers(val);
              });
            });
          },
        ),
        const VerticalGap.medium(),
        FutureBuilder<List<dynamic>>(
          future: _searchFuture,
          builder:
              (BuildContext context, AsyncSnapshot<List<dynamic>> snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: Text('Searching...'));
                }
                if (snapshot.hasData && snapshot.data!.isNotEmpty) {
                  List users = snapshot.data!;
                  return ListView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    shrinkWrap: true,
                    itemCount: users.length,
                    itemBuilder: (context, index) {
                      final Map user = users[index];
                      final String userId = (user['id'] as String?) ?? '';
                      return UserListTile(
                        user: user,
                        isAdding: _addingUserIds.contains(userId),
                        onAdd: _addRealUser,
                      );
                    },
                  );
                } else if (snapshot.hasData &&
                    snapshot.data!.isEmpty &&
                    searchWord.isNotEmpty) {
                  return const Center(child: Text('No players found.'));
                } else if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      'An error occurred while searching.'
                      '${snapshot.error}',
                    ),
                  );
                }
                return Container();
              },
        ),
      ],
    );
  }
}

enum _AddPlayerMode { realUser, dummy, copyFromEvent }

class UserListTile extends StatelessWidget {
  final Map user;
  final bool isAdding;
  final Future<void> Function(LeagueEventProvider provider, Map user) onAdd;

  const UserListTile({
    super.key,
    required this.user,
    required this.isAdding,
    required this.onAdd,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Consumer<LeagueEventProvider>(
        builder: (context, value, _) {
          return ListTile(
            title: AppText.bodySmall(
              user['displayName'],
              fontWeight: FontWeight.bold,
            ),
            trailing:
                value.activeEvent!.players != null &&
                    value.activeEvent!.players!.keys.contains(user['id'])
                ? TextButton.icon(
                    onPressed: () {},
                    label: Text(
                      'Added',
                      style: context.appText.bodySmall
                          .copyWith(fontWeight: FontWeight.bold)
                          .copyWith(
                            color: context.appColors.textPrimary.withValues(
                              alpha: 0.8,
                            ),
                          ),
                    ),
                    icon: Icon(Icons.check, color: context.appColors.success),
                  )
                : AppButton.text(
                    icon: Icons.add,
                    label: isAdding ? 'Adding...' : 'Add User',
                    size: AppButtonSize.compact,
                    isLoading: isAdding,
                    disabled: isAdding,
                    onPressed: () async {
                      await onAdd(value, user);
                    },
                  ),
          );
        },
      ),
    );
  }
}
