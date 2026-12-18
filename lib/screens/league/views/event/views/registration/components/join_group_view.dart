import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';

/// A lightweight view shown to Flex players (when grouping is enabled)
/// right after registration, letting them join an existing not-started
/// group for the current round or create & join a new empty group.
class JoinGroupView extends StatelessWidget {
  /// If true, the view acts in admin mode and will place [uid] into a group.
  final bool isAdmin;

  /// Target user to place in a group. If null, falls back to the current user (ep.uid).
  final String? uid;

  const JoinGroupView({super.key, this.isAdmin = false, this.uid});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final dimensions = context.appDimensions;
    final spacing = context.appSpacing;
    final pagePadding = dimensions.paddingPage;
    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppText.heading2(isAdmin ? 'Assign to group' : 'Join a group'),
            if (isAdmin && uid != null)
              Builder(
                builder: (context) {
                  final ep = Provider.of<LeagueEventProvider>(
                    context,
                    listen: false,
                  );
                  final match = ep.players.where((p) => p.uid == uid);
                  final String name = match.isNotEmpty
                      ? (match.first.displayName ?? uid!)
                      : (uid ?? '');
                  return FittedBox(
                    child: AppText.body(
                      'Player: $name',
                      fontWeight: FontWeight.bold,
                    ),
                  );
                },
              ),
          ],
        ),
      ),
      body: Consumer<LeagueEventProvider>(
        builder: (context, ep, _) {
          final bool isFlex = ep.eventType == EventType.flex;
          final bool allowsGrouping = ep.activeEvent?.allowsGrouping == true;
          final bool isFinished = ep.finished;
          final String? targetUid = uid ?? ep.uid;
          final bool isTargetRegistered = ep.players.any(
            (p) => p.uid == targetUid,
          );
          final int roundIndex = (ep.currentRound > 0)
              ? ep.currentRound - 1
              : 0;

          // Find the target player's current group in this round
          int? currentGroupNo;
          if (targetUid != null) {
            final match = ep.players.where((p) => p.uid == targetUid);
            if (match.isNotEmpty) {
              final rounds = match.first.rounds;
              if (rounds != null &&
                  roundIndex >= 0 &&
                  roundIndex < rounds.length) {
                currentGroupNo = rounds[roundIndex].group;
              }
            }
          }

          String? guardReason;
          if (!isFlex) {
            guardReason = 'This event is not Flex.';
          } else if (!allowsGrouping) {
            guardReason = 'Grouping is not enabled for this event.';
          } else if (ep.isDoubles &&
              targetUid != null &&
              ep.pairIdForUid(targetUid) == null) {
            guardReason = 'Choose a partner before joining a group.';
          } else if (!isTargetRegistered) {
            guardReason = isAdmin
                ? 'Selected player is not registered for this event.'
                : 'You are not registered for this event.';
          } else if (isFinished) {
            guardReason = 'The event has already started or finished.';
          }

          if (guardReason != null) {
            return Center(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  pagePadding.left,
                  pagePadding.top,
                  pagePadding.right,
                  pagePadding.bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppText.bodySmall(guardReason, textAlign: TextAlign.center),
                    const VerticalGap.medium(),
                    AppButton.primary(
                      label: 'Back',
                      icon: Icons.arrow_back,
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                  ],
                ),
              ),
            );
          }

          final groupsForRound = ep.getGroupsForRound(roundIndex);
          final int defaultMax = ep.activeEvent?.maxGroupSize ?? 5;
          final notStarted =
              groupsForRound.entries
                  .where((e) => (e.value['status'] ?? 'pending') != 'started')
                  .toList()
                ..sort((a, b) => a.key.compareTo(b.key));

          final int nextGroupNo = groupsForRound.isEmpty
              ? 1
              : (groupsForRound.keys.reduce((a, b) => a > b ? a : b) + 1);

          // Include empty/gap groups (e.g., group 2 missing when 1 and 3 exist)
          final Set<int> existingKeys = groupsForRound.keys.toSet();
          final int maxExisting = existingKeys.isEmpty
              ? 0
              : existingKeys.reduce((a, b) => a > b ? a : b);
          final List<MapEntry<int, Map<String, dynamic>>> displayGroups = [
            ...notStarted,
          ];
          for (int g = 1; g <= maxExisting; g++) {
            if (!existingKeys.contains(g)) {
              displayGroups.add(
                MapEntry<int, Map<String, dynamic>>(g, <String, dynamic>{
                  'members': <String, bool>{},
                  // no status => treated as not started
                }),
              );
            }
          }
          displayGroups.sort((a, b) => a.key.compareTo(b.key));
          final cardDecoration = BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(dimensions.radiusCard),
            border: Border.all(color: colors.surfaceMutedStrong),
          );

          Future<void> joinExisting(int groupNo) async {
            await ep.joinGroup(
              roundIndex: roundIndex,
              groupNo: groupNo,
              targetUid: targetUid,
            );
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    isAdmin
                        ? 'Placed in group $groupNo'
                        : 'Joined group $groupNo',
                  ),
                ),
              );
            }
          }

          Future<void> createAndJoin() async {
            await ep.joinGroup(
              roundIndex: roundIndex,
              groupNo: nextGroupNo,
              targetUid: targetUid,
            );
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    isAdmin
                        ? 'Created group $nextGroupNo and placed user'
                        : 'Created and joined group $nextGroupNo',
                  ),
                ),
              );
            }
          }

          Future<void> removeFromGroup() async {
            await ep.joinGroup(
              roundIndex: roundIndex,
              groupNo: 0,
              targetUid: targetUid,
            );
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Removed from group')),
              );
            }
          }

          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              pagePadding.left,
              pagePadding.top,
              pagePadding.right,
              pagePadding.bottom + spacing.verticalXl,
            ),
            child: Column(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppText.bodySmall(
                      isAdmin
                          ? 'Select an existing group to place the player or create a new one. Use “Remove from group” to clear their current assignment.'
                          : 'Choose an available group or create a new one.',
                      color: colors.textMuted,
                    ),
                  ],
                ),
                const VerticalGap.small(),
                if (notStarted.isEmpty)
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(
                        dimensions.radiusCard,
                      ),
                    ),
                    padding: dimensions.paddingCard,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        AppText.bodySmall(
                          'No groups yet for this round',
                          fontWeight: FontWeight.bold,
                          textAlign: TextAlign.center,
                        ),
                        const VerticalGap.small(),
                        AppButton.primary(
                          label: isAdmin
                              ? 'Create & place in group $nextGroupNo'
                              : 'Create & join group $nextGroupNo',
                          onPressed: (createAndJoin) as void Function()?,
                          icon: Icons.add,
                        ),
                      ],
                    ),
                  )
                else ...[
                  Container(
                    width: double.infinity,
                    decoration: cardDecoration,
                    padding: EdgeInsets.symmetric(
                      horizontal: spacing.verticalSm,
                      vertical: spacing.verticalSm,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppText.body(
                          'Existing groups (not started)',
                          fontWeight: FontWeight.bold,
                        ),
                        const VerticalGap.small(),
                        for (final e in displayGroups) ...[
                          _GroupTile(
                            entry: e,
                            isAdmin: isAdmin,
                            currentGroupNo: currentGroupNo,
                            defaultMax: defaultMax,
                            onRemove: removeFromGroup,
                            onJoin: () => joinExisting(e.key),
                          ),
                          const VerticalGap.tiny(),
                        ],
                        const VerticalGap.small(),
                        Center(
                          child: AppButton.primary(
                            label: isAdmin
                                ? 'Create Group $nextGroupNo and place player'
                                : 'Create Group $nextGroupNo and join',
                            onPressed: (createAndJoin) as void Function()?,
                            icon: Icons.add,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const VerticalGap.small(),
                AppText.bodySmall(
                  'A group can start when it meets the minimum size',
                  textAlign: TextAlign.center,
                  color: colors.textMuted,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _GroupTile extends StatelessWidget {
  final MapEntry<int, Map<String, dynamic>> entry;
  final bool isAdmin;
  final int? currentGroupNo;
  final int defaultMax;
  final Future<void> Function()? onRemove;
  final Future<void> Function() onJoin;

  const _GroupTile({
    required this.entry,
    required this.isAdmin,
    required this.currentGroupNo,
    required this.defaultMax,
    required this.onRemove,
    required this.onJoin,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final spacing = context.appSpacing;
    final dimensions = context.appDimensions;
    final gData = entry.value;
    final int current = (gData['members'] as Map?)?.length ?? 0;
    final int effectiveMax = (gData['maxSizeOverride'] is num)
        ? (gData['maxSizeOverride'] as num).toInt()
        : defaultMax;
    final bool isFull = current >= effectiveMax;
    final bool isCurrent =
        currentGroupNo != null && entry.key == currentGroupNo;

    String label;
    if (isAdmin) {
      final bool hasGroup = (currentGroupNo ?? 0) > 0;
      if (isCurrent) {
        label = 'Remove from group';
      } else if (hasGroup) {
        label = isFull ? 'Move here (full)' : 'Move here';
      } else {
        label = isFull ? 'Place here (full)' : 'Place here';
      }
    } else {
      if (isCurrent) {
        label = 'Leave group';
      } else {
        label = isFull ? 'Group full' : 'Join';
      }
    }

    final bool isActionDisabled =
        (!isAdmin && isFull && !isCurrent) || (isCurrent && onRemove == null);

    Future<void> handleTap() async {
      if (isCurrent) {
        await onRemove?.call();
      } else {
        await onJoin();
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: isCurrent
            ? colors.primary.withValues(alpha: 0.15)
            : colors.surface,
        borderRadius: BorderRadius.circular(dimensions.radiusCard),
        border: Border.all(
          color: isCurrent ? colors.primary : colors.surfaceMutedStrong,
        ),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: spacing.verticalSm,
        vertical: spacing.verticalSm,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText.bodySmall(
                  'Group ${entry.key}',
                  fontWeight: FontWeight.bold,
                ),
                const VerticalGap.tiny(),
                AppText.bodySmall(
                  'Players: $current/$effectiveMax',
                  color: colors.textMuted,
                ),
              ],
            ),
          ),
          const HorizontalGap.small(),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 180),
            child: SizedBox(
              height: 32,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: isCurrent ? colors.error : colors.secondary,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  minimumSize: const Size.fromHeight(32),
                ),
                onPressed: isActionDisabled ? null : handleTap,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: AppText.bodySmall(
                    label,
                    fontWeight: FontWeight.bold,
                    color: isCurrent ? colors.onError : colors.onSecondary,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
