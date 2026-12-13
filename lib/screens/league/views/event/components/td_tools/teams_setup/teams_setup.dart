import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/components/default_dialog.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/services/league/rating_balanced_pairing_service.dart';
import 'package:dgputt/screens/league/views/event/views/registration/components/join_pair_view.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class TeamsSetup extends StatelessWidget {
  final int index;
  final LeagueEventProvider value;

  const TeamsSetup({super.key, required this.index, required this.value});

  @override
  Widget build(BuildContext context) {
    return AppButton.primary(
      icon: Icons.groups,
      label: 'Teams',
      size: AppButtonSize.compact,
      onPressed: () => open(context, value),
    );
  }

  /// Opens the teams sheet, or says there is nobody to pair yet.
  static void open(BuildContext context, LeagueEventProvider value) {
    final int rosterCount = value.players.length;
    if (rosterCount == 0) {
      showDefaultDialog(
        context: context,
        title: 'No Players',
        content: AppText.body(
          'There are no registered players to pair.',
          context: context,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'Got it!',
              style: context.appText.body
                  .copyWith(fontWeight: FontWeight.bold)
                  .copyWith(color: context.appColors.secondary),
            ),
          ),
        ],
      );
      return;
    }
    showTeamsSetupBottomSheet(context);
  }

  static void showTeamsSetupBottomSheet(BuildContext context) {
    bottomSheetScrollcontrolled(
      context: context,
      header: 'Teams Setup',
      height: 0.9,
      content: [
        StatefulBuilder(
          builder: (context, StateSetter setState) {
            return _TeamsSetupSheet();
          },
        ),
      ],
    );
  }
}

class _TeamsSetupSheet extends StatelessWidget {
  /// Draws balanced teams and says plainly how much rating it had to go on,
  /// so an admin is never left guessing why a pairing looks arbitrary.
  Future<void> _balanceByRating(
    BuildContext context,
    LeagueEventProvider value,
  ) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final RatingBalancedDraw? draw = await value.generateRatingBalancedPairs();
    if (draw == null) return;

    final String message;
    if (draw.ratedCount == 0) {
      message =
          'Nobody left to pair has a putting rating yet, so the teams were '
          'drawn at random.';
    } else if (draw.unratedCount > 0) {
      final String players = draw.unratedCount == 1 ? 'player' : 'players';
      message =
          'Teams balanced by rating. ${draw.unratedCount} $players have no '
          'rating yet and were treated as the lowest rated.';
    } else {
      message = 'Teams balanced by rating.';
    }
    messenger.showSnackBar(SnackBar(content: AppText.body(message)));
    _reportMatchReset(messenger, value);
  }

  Future<void> _randomize(
    BuildContext context,
    LeagueEventProvider value,
  ) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    await value.generateRandomPairs();
    _reportMatchReset(messenger, value);
  }

  /// The single team a draw reopened was already in matches, so the draw
  /// deleted them. Say so, the admin has to set matches up again.
  void _reportMatchReset(
    ScaffoldMessengerState messenger,
    LeagueEventProvider value,
  ) {
    if (!value.lastTeamDrawResetMatches) return;
    messenger.showSnackBar(
      SnackBar(
        content: AppText.body(
          'The single team was in matches, so all matches were deleted. '
          'Set up matches again.',
        ),
      ),
    );
  }

  Future<void> _clearAllTeams(
    BuildContext context,
    LeagueEventProvider value,
  ) async {
    final bool scoringStarted = value.anyTeamHasStartedScoring;
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          title: AppText.body('Clear all teams?', fontWeight: FontWeight.bold),
          content: AppText.bodySmall(
            scoringStarted
                ? 'Scoring has already started for at least one team. '
                      'Clearing all teams removes every team and can remove '
                      'existing match setup and results. Continue?'
                : 'Every team is removed and all players go back to '
                      'unassigned. Any match setup is deleted too.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: AppText.body('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              child: AppText.body(
                'Clear all',
                fontWeight: FontWeight.bold,
                color: dialogCtx.appColors.error,
              ),
            ),
          ],
        );
      },
    );
    if (confirm != true) return;

    final TeamClearResult result = await value.clearAllTeams(
      force: scoringStarted,
    );
    if (!context.mounted) return;
    final String? message = switch (result) {
      TeamClearResult.cleared => 'All teams cleared.',
      TeamClearResult.clearedAndMatchesDeleted =>
        'All teams and matches cleared. Set up teams and matches again.',
      TeamClearResult.blockedScoringStarted =>
        'Scoring has started. Teams cannot be cleared now.',
      TeamClearResult.noPair => null,
    };
    if (message == null) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: AppText.body(message)));
  }

  Future<void> _clearTeam(
    BuildContext context,
    LeagueEventProvider value,
    String uid,
  ) async {
    final bool scoringStarted = value.teamHasStartedScoringForUid(uid);
    bool force = false;
    if (scoringStarted) {
      final bool? confirm = await showDialog<bool>(
        context: context,
        builder: (dialogCtx) {
          return AlertDialog(
            title: AppText.body('Delete Team?', fontWeight: FontWeight.bold),
            content: AppText.bodySmall(
              'Scoring has already started for this team. Deleting the team can remove existing match setup/results. Continue?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogCtx).pop(false),
                child: AppText.body('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.of(dialogCtx).pop(true),
                child: AppText.body('Delete', fontWeight: FontWeight.bold),
              ),
            ],
          );
        },
      );
      if (confirm != true) return;
      force = true;
    }

    final TeamClearResult result = await value.clearPairForUid(
      uid,
      force: force,
    );
    if (!context.mounted) return;

    switch (result) {
      case TeamClearResult.blockedScoringStarted:
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Scoring has started. Teams cannot be deleted now.'),
          ),
        );
        break;
      case TeamClearResult.clearedAndMatchesDeleted:
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Team cleared and all matches deleted. Set up matches again.',
            ),
          ),
        );
        break;
      case TeamClearResult.cleared:
        break;
      case TeamClearResult.noPair:
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Team could not be cleared.')),
        );
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<LeagueEventProvider>(
      builder: (context, value, _) {
        final colors = context.appColors;
        final dimensions = context.appDimensions;
        final spacing = context.appSpacing;
        final bool useCheckIn =
            value.checkIn ||
            value.players.any(
              (p) => (p.checkedIn ?? false) || (p.checkedOut ?? false),
            );
        final List<LeaguePlayer> allPlayers = List<LeaguePlayer>.from(
          value.players,
        );
        final Set<String> checkedInUids = {
          for (final p in allPlayers)
            if (p.uid != null &&
                (p.checkedIn ?? false) &&
                !(p.checkedOut ?? false))
              p.uid!,
        };
        final List<LeaguePlayer> pairingRoster = useCheckIn
            ? allPlayers.where((p) => checkedInUids.contains(p.uid)).toList()
            : allPlayers;
        final List<LeaguePlayer> players = List<LeaguePlayer>.from(allPlayers);
        players.sort(
          (a, b) => (a.displayName ?? '').compareTo(b.displayName ?? ''),
        );

        final int pairedCount = pairingRoster
            .where((p) => (p.pairId?.isNotEmpty ?? false))
            .length;
        final int total = pairingRoster.length;
        final int unpairedCount = total - pairedCount;
        // A player alone on a team that has not scored goes back into the
        // draw, so one late arrival is enough to draw again.
        final int drawPoolCount = value.drawPoolCount;
        final bool canDraw =
            unpairedCount >= 1 && drawPoolCount >= 2 && !value.teamDrawBusy;
        final bool hasAnyTeam = players.any(
          (p) => p.pairId?.isNotEmpty ?? false,
        );
        // Only ever one single team: with someone already alone, the last
        // player is paired with them instead.
        final bool allowSingleTeam =
            total.isOdd && unpairedCount == 1 && value.soloTeamUids.isEmpty;
        final int notCheckedInCount = useCheckIn
            ? (allPlayers.length - total)
            : 0;

        final Map<String, List<LeaguePlayer>> pairGroups = {};
        for (final p in players) {
          final String key = (p.pairId != null && p.pairId!.isNotEmpty)
              ? p.pairId!
              : 'solo:${p.uid ?? p.displayName ?? 'unknown'}';
          pairGroups.putIfAbsent(key, () => []).add(p);
        }

        final List<List<LeaguePlayer>> entries = pairGroups.values.toList()
          ..sort((a, b) {
            final String aName = a.first.displayName ?? '';
            final String bName = b.first.displayName ?? '';
            return aName.compareTo(bName);
          });

        return Padding(
          padding: EdgeInsets.fromLTRB(
            dimensions.paddingPage.left,
            spacing.verticalSm,
            dimensions.paddingPage.right,
            spacing.verticalSm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText.bodySmall(
                useCheckIn
                    ? 'Paired $pairedCount of $total checked-in players'
                    : 'Paired $pairedCount of $total players',
                fontWeight: FontWeight.bold,
              ),
              if (useCheckIn && notCheckedInCount > 0) ...[
                const VerticalGap.tiny(),
                AppText.bodySmall(
                  '$notCheckedInCount not checked in',
                  color: colors.textMuted,
                ),
              ],
              const VerticalGap.tiny(),
              AppButton.primary(
                label: canDraw || value.teamDrawBusy
                    ? 'Randomize remaining teams'
                    : 'All teams set',
                onPressed: canDraw ? () => _randomize(context, value) : null,
                size: AppButtonSize.compact,
              ),
              if (canDraw) ...[
                const VerticalGap.tiny(),
                AppButton.secondary(
                  label: 'Balance remaining teams by rating',
                  icon: Icons.balance,
                  size: AppButtonSize.compact,
                  onPressed: () => _balanceByRating(context, value),
                ),
                const VerticalGap.tiny(),
                AppText.label(
                  'Pairs the highest rated player with the lowest, then the '
                  'next pair inwards. With an odd number the middle player '
                  'plays alone. A player already alone goes back into the '
                  'draw first.',
                ),
              ],
              if (hasAnyTeam) ...[
                const VerticalGap.tiny(),
                AppButton.destructive(
                  label: 'Clear all teams',
                  icon: Icons.delete_sweep_outlined,
                  size: AppButtonSize.compact,
                  onPressed: value.teamDrawBusy
                      ? null
                      : () => _clearAllTeams(context, value),
                ),
              ],
              const VerticalGap.tiny(),
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: entries.length,
                separatorBuilder: (_, __) => const VerticalGap.tiny(),
                itemBuilder: (context, index) {
                  final group = entries[index];
                  final LeaguePlayer first = group.first;
                  final LeaguePlayer? mate = group.length > 1 ? group[1] : null;
                  final String? pairId = first.pairId;
                  final String nameA =
                      first.displayName ?? first.uid ?? 'Unknown';
                  final String nameB = mate == null
                      ? 'single'
                      : (mate.displayName ?? mate.uid ?? 'Unknown');
                  final bool firstCheckedIn =
                      !useCheckIn ||
                      (first.uid != null && checkedInUids.contains(first.uid));
                  final bool mateCheckedIn =
                      !useCheckIn ||
                      mate == null ||
                      (mate.uid != null && checkedInUids.contains(mate.uid));
                  final bool groupFullyCheckedIn =
                      firstCheckedIn && mateCheckedIn;
                  final int activeMembers = [
                    if (firstCheckedIn) 1,
                    if (mateCheckedIn) 1,
                  ].length;
                  final List<String> notCheckedNames = [
                    if (!firstCheckedIn) nameA,
                    if (!mateCheckedIn) nameB,
                  ];
                  final bool hasPairId = pairId != null && pairId.isNotEmpty;
                  final bool isSingleAssigned = mate == null && hasPairId;
                  final bool isUnassigned = mate == null && !hasPairId;
                  final bool isPartialTeam =
                      hasPairId && mate != null && activeMembers < 2;
                  final String? teamDivision = value.divisionsEnabled
                      ? value.pairDivisionForId(pairId)
                      : null;

                  final Color statusBorder = isUnassigned || isPartialTeam
                      ? colors.errorMuted
                      : isSingleAssigned
                      ? colors.successMutedStrong
                      : colors.surfaceMutedStrong;
                  return Container(
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(
                        dimensions.radiusCard,
                      ),
                      border: Border.all(color: statusBorder),
                    ),
                    padding: EdgeInsets.symmetric(
                      horizontal: spacing.verticalSm,
                      vertical: spacing.verticalXs,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AppText.body(
                                value.pairNameForId(first.pairId) ??
                                    (mate == null ? nameA : '$nameA / $nameB'),
                                fontWeight: FontWeight.bold,
                              ),
                              if (teamDivision != null &&
                                  teamDivision.isNotEmpty)
                                Container(
                                  margin: const EdgeInsets.only(top: 4),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colors.secondary.withValues(
                                      alpha: 0.15,
                                    ),
                                    borderRadius: BorderRadius.circular(50),
                                  ),
                                  child: AppText.label(
                                    teamDivision.toUpperCase(),
                                    fontWeight: FontWeight.bold,
                                    color: colors.secondary,
                                  ),
                                ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.surfaceMutedStrong.withValues(
                                    alpha: 0.85,
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: AppText.bodySmall(
                                  mate == null
                                      ? '$nameA single'
                                      : '$nameA / $nameB',
                                  color: colors.textMuted,
                                ),
                              ),
                              if (isSingleAssigned || isUnassigned) ...[
                                const VerticalGap.tiny(),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isUnassigned
                                        ? colors.errorMuted
                                        : colors.successMutedStrong,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: AppText.label(
                                    isUnassigned ? 'UNASSIGNED' : 'ASSIGNED',
                                    color: colors.onSecondary,
                                  ),
                                ),
                              ],
                              if (isPartialTeam) ...[
                                const VerticalGap.tiny(),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colors.errorMuted,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: AppText.label(
                                    'WAITING FOR TEAMMATE: $activeMembers/2 ACTIVE',
                                    color: colors.onSecondary,
                                  ),
                                ),
                              ],
                              if (useCheckIn && notCheckedNames.isNotEmpty) ...[
                                const VerticalGap.tiny(),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colors.errorMuted,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: AppText.label(
                                    'NOT CHECKED IN: ${notCheckedNames.join(' / ')}',
                                    color: colors.onSecondary,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (hasPairId)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Edit team',
                                visualDensity: VisualDensity.compact,
                                constraints: const BoxConstraints(
                                  minWidth: 32,
                                  minHeight: 32,
                                ),
                                icon: Icon(Icons.edit, color: colors.secondary),
                                onPressed: () async {
                                  final String pairId = first.pairId!;
                                  final TextEditingController controller =
                                      TextEditingController(
                                        text: value.pairNameForId(pairId),
                                      );
                                  String selectedDivision =
                                      value.pairDivisionForId(pairId) ?? '';
                                  if (selectedDivision.isNotEmpty &&
                                      !value.divisions.contains(
                                        selectedDivision,
                                      )) {
                                    selectedDivision = '';
                                  }
                                  await showDialog(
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
                                                hintText:
                                                    'Default: both player names',
                                              ),
                                            ),
                                            if (value.divisionsEnabled) ...[
                                              const VerticalGap.small(),
                                              DropdownButtonFormField<String>(
                                                initialValue:
                                                    selectedDivision.isNotEmpty
                                                    ? selectedDivision
                                                    : '',
                                                decoration:
                                                    const InputDecoration(
                                                      labelText: 'Division',
                                                    ),
                                                items: [
                                                  DropdownMenuItem(
                                                    value: '',
                                                    child: AppText.bodySmall(
                                                      'None',
                                                      color: dialogCtx
                                                          .appColors
                                                          .textMuted,
                                                    ),
                                                  ),
                                                  ...value.divisions.map(
                                                    (code) => DropdownMenuItem(
                                                      value: code,
                                                      child: AppText.bodySmall(
                                                        code,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                                onChanged: (val) {
                                                  setState(() {
                                                    selectedDivision =
                                                        val ?? '';
                                                  });
                                                },
                                              ),
                                            ],
                                          ],
                                        ),
                                        actions: [
                                          Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.stretch,
                                            children: [
                                              AppButton.ghost(
                                                onPressed: () => Navigator.of(
                                                  dialogCtx,
                                                ).pop(),
                                                label: 'Cancel',
                                              ),
                                              const VerticalGap.small(),
                                              AppButton.ghost(
                                                onPressed: () async {
                                                  final String?
                                                  randomName = value
                                                      .generateRandomTeamNameForPairId(
                                                        pairId,
                                                      );
                                                  if (randomName == null ||
                                                      randomName.isEmpty) {
                                                    return;
                                                  }
                                                  controller.text = randomName;
                                                },
                                                label: 'Random',
                                              ),
                                              const VerticalGap.small(),
                                              AppButton.ghost(
                                                onPressed: () =>
                                                    controller.clear(),
                                                label: 'Use player names',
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
                                                      division:
                                                          selectedDivision
                                                              .isEmpty
                                                          ? null
                                                          : selectedDivision,
                                                    );
                                                  }
                                                  if (dialogCtx.mounted) {
                                                    Navigator.of(
                                                      dialogCtx,
                                                    ).pop();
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
                                },
                              ),
                              IconButton(
                                tooltip: 'Clear team',
                                visualDensity: VisualDensity.compact,
                                constraints: const BoxConstraints(
                                  minWidth: 32,
                                  minHeight: 32,
                                ),
                                icon: Icon(
                                  Icons.delete_outline,
                                  color: colors.error,
                                ),
                                onPressed: () async {
                                  final String? uid = first.uid;
                                  if (uid == null) return;
                                  await _clearTeam(context, value, uid);
                                },
                              ),
                            ],
                          )
                        else if (mate == null)
                          allowSingleTeam
                              ? AppButton.primary(
                                  label: groupFullyCheckedIn
                                      ? 'Assign single team'
                                      : 'Check-in required',
                                  onPressed: () async {
                                    if (!groupFullyCheckedIn) return;
                                    final String? uid = first.uid;
                                    if (uid == null) return;
                                    await value.createSingleTeamForUid(uid);
                                  },
                                  size: AppButtonSize.compact,
                                )
                              : AppButton.primary(
                                  label: groupFullyCheckedIn
                                      ? 'Assign'
                                      : 'Check-in required',
                                  onPressed: () async {
                                    if (!groupFullyCheckedIn) return;
                                    final String? uid = first.uid;
                                    if (uid == null) return;
                                    await Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => JoinPairView(
                                          isAdmin: true,
                                          uid: uid,
                                        ),
                                      ),
                                    );
                                  },
                                  size: AppButtonSize.compact,
                                )
                        else
                          AppButton.ghost(
                            label: 'Clear',
                            onPressed: () async {
                              final String? uid = first.uid;
                              if (uid == null) return;
                              await _clearTeam(context, value, uid);
                            },
                            size: AppButtonSize.compact,
                          ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}
