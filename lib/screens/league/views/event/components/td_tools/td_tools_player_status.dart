import 'package:dgputt/models/round.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dgputt/screens/league/views/event/views/registration/components/join_group_view.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';

class TdToolsPlayerStatus extends StatelessWidget {
  final LeagueEventProvider value;
  final int index;

  const TdToolsPlayerStatus({
    super.key,
    required this.value,
    required this.index,
  });

  @override
  Widget build(BuildContext context) {
    List<LeaguePlayer> players = value.checkedInPlayers;
    final bool isDoubles = value.isDoubles;
    final Map<String, List<LeaguePlayer>> teamMembers = {};
    for (final p in players) {
      final String key = (p.pairId != null && p.pairId!.isNotEmpty)
          ? p.pairId!
          : 'solo:${p.uid ?? p.displayName ?? 'unknown'}';
      teamMembers.putIfAbsent(key, () => []).add(p);
    }
    final List<List<LeaguePlayer>> teams = teamMembers.values.toList();
    final bool showFillGroupsButton =
        value.allowsGrouping &&
        (isDoubles
            ? _hasUngroupedTeams(teams)
            : value.hasUngroupedPlayers(index));

    // Compute counts
    final int requiredPutts = _requiredPutts;
    int finishedCount = 0;
    int ongoingCount = 0;
    if (isDoubles) {
      for (final team in teams) {
        final String status = _teamStatus(team, requiredPutts);
        if (status == 'Finished') finishedCount++;
        if (status == 'Ongoing') ongoingCount++;
      }
    } else {
      for (final p in players) {
        final String status = _playerStatus(p, requiredPutts);
        if (status == 'Finished') finishedCount++;
        if (status == 'Ongoing') ongoingCount++;
      }
    }

    // Group players by their current round group number
    final Map<int, List<LeaguePlayer>> groupedPlayers = {};
    final Map<int, List<List<LeaguePlayer>>> groupedTeams = {};
    if (isDoubles) {
      for (final team in teams) {
        final int key = _teamGroupNumber(team);
        groupedTeams.putIfAbsent(key, () => []).add(team);
      }
    } else {
      for (final p in players) {
        final int? groupNo = (p.rounds != null && index < p.rounds!.length)
            ? p.rounds![index].group
            : null;
        final int key = groupNo ?? 0; // 0 = ungrouped
        groupedPlayers.putIfAbsent(key, () => []).add(p);
      }
    }

    // Sort groups numerically, with ungrouped (0) last
    final sortedGroupKeys =
        (isDoubles ? groupedTeams.keys : groupedPlayers.keys).toList()..sort(
          (a, b) => a == 0
              ? 1
              : b == 0
              ? -1
              : a.compareTo(b),
        );

    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: Column(
        children: [
          Row(
            children: [
              AppText.body(
                isDoubles ? 'Team Status' : 'Player Status',
                fontWeight: FontWeight.bold,
              ),
              const HorizontalGap.small(),
              if (showFillGroupsButton)
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 140),
                  child: SizedBox(
                    height: 32,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: context.appColors.secondary,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      onPressed: () async {
                        await value.autoFillGroups(roundIndex: index);
                      },
                      child: FittedBox(
                        child: AppText.bodySmall(
                          'Fill groups',
                          fontWeight: FontWeight.bold,
                          color: context.appColors.onSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          Expanded(
            child: ListView(
              shrinkWrap: true,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 4,
                    horizontal: 2,
                  ),
                  child: AppText.bodySmall(
                    isDoubles
                        ? 'Teams ${teams.length} • Finished $finishedCount • Ongoing $ongoingCount'
                        : 'Total ${players.length} • Finished $finishedCount • Ongoing $ongoingCount',
                    color: context.appColors.textMuted,
                  ),
                ),
                if (isDoubles)
                  for (final groupNo in sortedGroupKeys)
                    for (final team in groupedTeams[groupNo] ?? const [])
                      _buildTeamRow(context, team),
                if (!isDoubles)
                  for (final groupNo in sortedGroupKeys)
                    for (final player in groupedPlayers[groupNo]!)
                      _buildPlayerRow(context, player, players.indexOf(player)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  bool _hasUngroupedTeams(List<List<LeaguePlayer>> teams) {
    for (final team in teams) {
      final int group = _teamGroupNumber(team);
      if (group <= 0) return true;
    }
    return false;
  }

  int _teamGroupNumber(List<LeaguePlayer> team) {
    final Set<int> groups = {};
    for (final p in team) {
      final int? groupNo = (p.rounds != null && index < p.rounds!.length)
          ? p.rounds![index].group
          : null;
      if (groupNo != null) groups.add(groupNo);
    }
    if (groups.length == 1) {
      return groups.first;
    }
    return 0;
  }

  int get _requiredPutts =>
      value.activeEvent?.totalPuttsRequiredForRound(index) ?? 36;

  String _playerStatus(LeaguePlayer player, int requiredPutts) {
    final List<dynamic>? roundsList = player.rounds;
    final dynamic roundData = (roundsList != null && index < roundsList.length)
        ? roundsList[index]
        : null;
    final bool scoresSaved = roundData?.finished == true;
    final int puttsSoFar = roundData?.putts ?? 0;
    // Target-score rounds end on the target, not on a putt count.
    final bool complete = roundData is Round
        ? value.isRoundComplete(roundData, owner: player, roundIndex: index)
        : puttsSoFar >= requiredPutts;
    if (puttsSoFar == 0) {
      return 'Not Started';
    } else if (scoresSaved && !complete) {
      return 'DNF';
    } else if (complete) {
      return 'Finished';
    }
    return 'Ongoing';
  }

  String _teamStatus(List<LeaguePlayer> team, int requiredPutts) {
    bool anyOngoing = false;
    bool allFinished = true;
    for (final p in team) {
      final String status = _playerStatus(p, requiredPutts);
      if (status == 'DNF') return 'DNF';
      if (status == 'Ongoing') anyOngoing = true;
      if (status != 'Finished') allFinished = false;
    }
    if (allFinished) return 'Finished';
    if (anyOngoing) return 'Ongoing';
    return 'Not Started';
  }

  Widget _buildTeamRow(BuildContext context, List<LeaguePlayer> team) {
    final LeaguePlayer first = team.first;
    final String label = value.pairLabelForPlayer(first);
    final int requiredPutts = _requiredPutts;
    final String status = _teamStatus(team, requiredPutts);
    final int groupNo = _teamGroupNumber(team);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 0, horizontal: 6),
          child: Row(
            children: [
              Expanded(
                flex: 4,
                child: AppText.bodySmall(label, fontWeight: FontWeight.bold),
              ),
              if (value.allowsGrouping)
                Expanded(
                  flex: 1,
                  child: Center(
                    child: AppText.body(
                      groupNo > 0 ? '$groupNo' : '-',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              if (value.allowsGrouping)
                Expanded(
                  flex: 3,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      foregroundColor: context.appColors.onPrimary,
                      backgroundColor: context.appColors.primary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6),
                      ),
                      minimumSize: const Size(40, 24),
                    ),
                    onPressed: first.uid == null
                        ? null
                        : () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => JoinGroupView(
                                  isAdmin: true,
                                  uid: first.uid,
                                ),
                              ),
                            );
                          },
                    icon: const Icon(Icons.edit, size: 12),
                    label: AppText.bodySmall(
                      'Group',
                      fontWeight: FontWeight.bold,
                      color: context.appColors.onPrimary,
                    ),
                  ),
                ),
              Expanded(
                flex: 3,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: status == 'Not Started'
                            ? context.appColors.error
                            : status == 'DNF'
                            ? context.appColors.warning
                            : status == 'Finished'
                            ? context.appColors.success
                            : context.appColors.primary,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: AppText.bodySmall(
                        status,
                        fontWeight: FontWeight.bold,
                        color: context.appColors.onSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Divider(height: 4, color: context.appColors.textMuted, thickness: .5),
      ],
    );
  }

  Widget _buildPlayerRow(
    BuildContext context,
    LeaguePlayer player,
    int playerIndex,
  ) {
    final int requiredPutts = _requiredPutts;
    final String status = _playerStatus(player, requiredPutts);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 0, horizontal: 6),
          child: Row(
            children: [
              Expanded(
                flex: 4,
                child: AppText.bodySmall(
                  player.displayName ?? 'Player ${playerIndex + 1}',
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (value.allowsGrouping)
                Expanded(
                  flex: 1,
                  child: Center(
                    child: AppText.body(
                      player.rounds != null &&
                              index < player.rounds!.length &&
                              player.rounds![index].group != null
                          ? '${player.rounds![index].group}'
                          : '-',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              if (value.allowsGrouping)
                Expanded(
                  flex: 3,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      foregroundColor: context.appColors.onPrimary,
                      backgroundColor: context.appColors.primary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          6,
                        ), // rectangular corners
                      ),
                      minimumSize: const Size(40, 24),
                    ),
                    onPressed: player.uid == null
                        ? null
                        : () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => JoinGroupView(
                                  isAdmin: true,
                                  uid: player.uid,
                                ),
                              ),
                            );
                          },
                    icon: const Icon(Icons.edit, size: 12),
                    label: AppText.bodySmall(
                      'Group',
                      fontWeight: FontWeight.bold,
                      color: context.appColors.onPrimary,
                    ),
                  ),
                ),
              Expanded(
                flex: 3,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: status == 'Not Started'
                            ? context.appColors.error
                            : status == 'DNF'
                            ? context.appColors.warning
                            : status == 'Finished'
                            ? context.appColors.success
                            : context.appColors.primary,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: AppText.bodySmall(
                        status,
                        fontWeight: FontWeight.bold,
                        color: context.appColors.onSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Divider(height: 4, color: context.appColors.textMuted, thickness: .5),
      ],
    );
  }
}
