import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:material_ui/material_ui.dart';

import 'dart:math' as math;

import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class TdToolsGroupsStatus extends StatelessWidget {
  final LeagueEventProvider value;
  final int index;

  const TdToolsGroupsStatus({
    super.key,
    required this.value,
    required this.index,
  });

  @override
  Widget build(BuildContext context) {
    final int currentRound = value.currentRound;
    final List<LeaguePlayer> checkedInPlayers = value.checkedInPlayers;

    // If no rounds have started yet, avoid negative indexing and show a stub.
    if (currentRound <= 0) {
      return Column(
        children: [
          AppText.body('Status of Groups', fontWeight: FontWeight.bold),
          Expanded(
            child: Center(
              child: AppText.bodySmall('No round has started yet.'),
            ),
          ),
        ],
      );
    }

    // Step 1: Determine the highest group number
    int highestGroupNumber = 0;
    for (final player in checkedInPlayers) {
      final rounds = player.rounds;
      if (rounds == null || rounds.length < currentRound) continue;
      final int? g = rounds[currentRound - 1].group;
      if (g != null) {
        highestGroupNumber = math.max(highestGroupNumber, g);
      }
    }

    // Step 2: Organize players into groups
    Map<int, List<LeaguePlayer>> groups = {};
    for (var player in checkedInPlayers) {
      final rounds = player.rounds;
      if (rounds == null || rounds.length < currentRound) continue;
      int? groupNumber = rounds[currentRound - 1].group;
      if (groupNumber == null) continue;
      groups.putIfAbsent(groupNumber, () => []);
      groups[groupNumber]!.add(player);
    }

    // Step 3: Adjust the ListView.builder
    return Column(
      children: [
        AppText.body('Status of Groups', fontWeight: FontWeight.bold),
        Expanded(
          child: ListView.builder(
            shrinkWrap: true,
            itemCount:
                highestGroupNumber, // This should be the number of groups
            itemBuilder: (context, index) {
              // Adjust index to match group numbers (if group numbers start from 1)
              int groupNumber =
                  index + 1; // Assuming group numbers start from 1
              List<LeaguePlayer> playersInGroup = groups[groupNumber] ?? [];
              bool groupNotStarted = playersInGroup.every((player) {
                final rounds = player.rounds;
                if (rounds == null || rounds.length < currentRound) {
                  return true;
                }
                return (rounds[currentRound - 1].putts ?? 0) == 0;
              });
              final int requiredPutts =
                  value.activeEvent?.totalPuttsRequiredForRound(
                    currentRound - 1,
                  ) ??
                  36;
              bool groupIsFinished = playersInGroup.every((player) {
                final rounds = player.rounds;
                if (rounds == null || rounds.length < currentRound) {
                  return false;
                }
                return value.isTargetRound
                    ? value.isRoundComplete(
                        rounds[currentRound - 1],
                        owner: player,
                        roundIndex: currentRound - 1,
                      )
                    : (rounds[currentRound - 1].putts ?? 0) == requiredPutts;
              });
              bool groupScoresSaved = playersInGroup.every((player) {
                final rounds = player.rounds;
                if (rounds == null || rounds.length < currentRound) {
                  return false;
                }
                return rounds[currentRound - 1].finished == true;
              });

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 4,
                      horizontal: 16,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        AppText.bodySmall(
                          'Group $groupNumber',
                          fontWeight: FontWeight.bold,
                        ),
                        Builder(
                          builder: (_) {
                            String status;
                            Color statusColor;
                            if (groupScoresSaved) {
                              status = 'Saved';
                              statusColor = context.appColors.success;
                            } else if (groupIsFinished) {
                              status = 'Finished';
                              statusColor = context.appColors.success;
                            } else if (groupNotStarted) {
                              status = 'Not Started';
                              statusColor = context.appColors.error;
                            } else {
                              status = 'Ongoing';
                              statusColor = context.appColors.primary;
                            }
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: statusColor,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: AppText.bodySmall(
                                status,
                                fontWeight: FontWeight.bold,
                                color: context.appColors.onSecondary,
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  Divider(
                    color: context.appColors.textPrimary.withValues(alpha: 0.5),
                    thickness: .5,
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
