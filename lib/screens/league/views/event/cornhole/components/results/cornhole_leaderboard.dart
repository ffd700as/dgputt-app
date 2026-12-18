import 'package:dgputt/components/rating/player_rating_label.dart';
import 'package:dgputt/models/cornhole_models.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/screens/league/views/event/cornhole/components/results/match_card.dart';
import 'package:dgputt/screens/league/views/event/views/results/components/player_identity_tokens.dart';
import 'package:dgputt/screens/league/views/event/views/results/components/results_division_badge.dart';
import 'package:dgputt/screens/league/views/event/views/results/components/results_row_tile.dart';
import 'package:dgputt/screens/league/views/event/views/results/components/results_table_header.dart';
import 'package:dgputt/services/league/cornhole_standings_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';

enum CornholeLeaderboardSort { position, hitPct }

class CornholeLeaderboard extends StatefulWidget {
  const CornholeLeaderboard({super.key});

  @override
  State<CornholeLeaderboard> createState() => _CornholeLeaderboardState();
}

class _CornholeLeaderboardState extends State<CornholeLeaderboard> {
  CornholeLeaderboardSort _sortMode = CornholeLeaderboardSort.position;

  @override
  Widget build(BuildContext context) {
    return Consumer<LeagueEventProvider>(
      builder: (context, eventProvider, _) {
        final bool isDoubles = eventProvider.isDoubles;
        final bool hasAnyPlayers = eventProvider.players.isNotEmpty;
        const String allDivisionsOption = '__ALL__';
        final bool showDivisionFilter =
            eventProvider.divisionsEnabled &&
            eventProvider.divisions.isNotEmpty;
        final List<String> divisionOptions = <String>[
          allDivisionsOption,
          ...eventProvider.divisions,
        ];
        final String selectedDivision =
            eventProvider.selectedDivisionFilter ?? allDivisionsOption;
        final List<LeaguePlayer> filteredPlayers =
            eventProvider.divisionFilteredPlayers;
        // Floating teams are redrawn every round, so the table is per player:
        // a player carries the points of every team they were part of.
        final bool teamRows = isDoubles && !eventProvider.isFloatingTeams;
        final Map<String, String> memberToPair = {};
        if (teamRows) {
          for (final p in filteredPlayers) {
            final String? memberUid = p.uid;
            final String? pairId = p.pairId;
            if (memberUid == null || pairId == null || pairId.isEmpty) continue;
            memberToPair[memberUid] = pairId;
          }
        }
        final List<LeaguePlayer> players = teamRows
            ? (() {
                final Map<String, List<LeaguePlayer>> teams = {};
                for (final p in filteredPlayers) {
                  final String? key = p.pairId ?? p.uid;
                  if (key == null || key.isEmpty) continue;
                  teams.putIfAbsent(key, () => []).add(p);
                }
                return [
                  for (final entry in teams.entries)
                    LeaguePlayer(
                      uid: entry.key,
                      displayName: eventProvider.teamLabelForMembers(
                        entry.value,
                        pairId: entry.key,
                      ),
                    ),
                ];
              })()
            : [...filteredPlayers];

        final bool hasPlayersInDivision = players.isNotEmpty;

        final CornholeStandings standings = CornholeStandingsService.build(
          entrantUids: players.map((p) => p.uid).whereType<String>(),
          matchesPerRound: eventProvider.matchesPerRound,
          memberToPair: memberToPair,
          isDoubles: isDoubles,
          floatingTeams: eventProvider.isFloatingTeams,
        );

        // The table reads these by uid; the standings own how they are worked
        // out, so the shared result card cannot disagree with this screen.
        // Where draws are allowed a win alone no longer ranks, so the column
        // shows match points instead of wins.
        final bool drawsAllowed =
            eventProvider.activeEvent?.drawsAllowed ?? false;
        final Map<String, int> points = {
          for (final s in standings.all)
            s.uid: drawsAllowed ? s.livePoints : s.liveWins,
        };
        final Map<String, int> hits = {
          for (final s in standings.all) s.uid: s.hits,
        };
        final Map<String, int> attempts = {
          for (final s in standings.all) s.uid: s.attempts,
        };

        double hitPctFor(String? uid) => standings[uid]?.hitPct ?? -1;

        // A team leading its match in progress holds a provisional win, which
        // can move it past a team it trails on finished matches only.
        final List<CornholeStanding> liveRanked = [
          for (int i = 0; i < standings.ranked.length; i++) standings.ranked[i],
        ];
        final Map<String, int> rankedIndex = {
          for (int i = 0; i < liveRanked.length; i++) liveRanked[i].uid: i,
        };
        liveRanked.sort((a, b) {
          final int byPoints = b.livePoints.compareTo(a.livePoints);
          return byPoints != 0
              ? byPoints
              : rankedIndex[a.uid]!.compareTo(rankedIndex[b.uid]!);
        });
        final Map<String, int> basePositions = {
          for (int i = 0; i < liveRanked.length; i++) liveRanked[i].uid: i + 1,
        };
        final Map<String, CornholeLiveStatus> liveStatus = {
          for (final s in standings.all)
            if (s.liveStatus != null) s.uid: s.liveStatus!,
        };
        final List<LeaguePlayer> positionSorted = [...players]
          ..sort(
            (a, b) => (basePositions[a.uid] ?? players.length + 1).compareTo(
              basePositions[b.uid] ?? players.length + 1,
            ),
          );

        final List<LeaguePlayer> displayPlayers = List<LeaguePlayer>.from(
          positionSorted,
        );

        int compareByBase(LeaguePlayer a, LeaguePlayer b) {
          return (basePositions[a.uid] ?? 0).compareTo(
            basePositions[b.uid] ?? 0,
          );
        }

        switch (_sortMode) {
          case CornholeLeaderboardSort.position:
            break;
          case CornholeLeaderboardSort.hitPct:
            displayPlayers.sort((a, b) {
              final int hitCmp = hitPctFor(b.uid).compareTo(hitPctFor(a.uid));
              if (hitCmp != 0) return hitCmp;
              return compareByBase(a, b);
            });
            break;
        }

        final finished = eventProvider.eventState == EventState.finished;

        return Container(
          color: context.appColors.surface,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(8),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        color: !finished
                            ? context.appColors.primary.withValues(alpha: 0.5)
                            : context.appColors.successMutedStrong,
                      ),
                      child: AppText.bodySmall(
                        !finished ? 'Ongoing' : 'Event Finished',
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppText.bodySmall('Sort by:'),
                        const HorizontalGap.small(),
                        DropdownButtonHideUnderline(
                          child: DropdownButton<CornholeLeaderboardSort>(
                            borderRadius: BorderRadius.circular(16),
                            elevation: 1,
                            value: _sortMode,
                            style: context.appText.bodySmall.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                            onChanged: (mode) {
                              if (mode == null) return;
                              setState(() => _sortMode = mode);
                            },
                            items: CornholeLeaderboardSort.values
                                .map(
                                  (mode) => DropdownMenuItem(
                                    value: mode,
                                    child: Text(_sortOptionLabel(mode)),
                                  ),
                                )
                                .toList(),
                          ),
                        ),
                        if (showDivisionFilter) ...[
                          const HorizontalGap.small(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: context.appColors.surfaceMuted,
                              borderRadius: BorderRadius.circular(
                                context.appDimensions.radiusButton,
                              ),
                            ),
                            child: DropdownButton<String>(
                              value: selectedDivision,
                              isDense: true,
                              underline: const SizedBox.shrink(),
                              icon: Icon(
                                Icons.filter_list,
                                color: context.appColors.textPrimary,
                              ),
                              onChanged: (value) {
                                if (value == null) return;
                                if (value == allDivisionsOption) {
                                  eventProvider.setDivisionFilter(null);
                                } else {
                                  eventProvider.setDivisionFilter(value);
                                }
                              },
                              items: divisionOptions
                                  .map(
                                    (code) => DropdownMenuItem<String>(
                                      value: code,
                                      child: AppText.bodySmall(
                                        code == allDivisionsOption
                                            ? 'All'
                                            : code,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
                if (!hasAnyPlayers)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: AppText.bodySmall('No players'),
                  )
                else if (!hasPlayersInDivision)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: AppText.bodySmall('No players in this division'),
                  )
                else
                  _buildTable(
                    context,
                    eventProvider,
                    displayPlayers,
                    basePositions,
                    points,
                    hits,
                    attempts,
                    liveStatus,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// The standings, built from the same row and header widgets the putting
  /// formats use. Cornhole counts won matches where they count hits, so the
  /// last column is Wins, or match points where the event allows draws.
  Widget _buildTable(
    BuildContext context,
    LeagueEventProvider eventProvider,
    List<LeaguePlayer> orderedPlayers,
    Map<String, int> basePositions,
    Map<String, int> points,
    Map<String, int> hits,
    Map<String, int> attempts,
    Map<String, CornholeLiveStatus> liveStatus,
  ) {
    final bool showStatus = orderedPlayers.any(
      (p) => liveStatus.containsKey(p.uid),
    );
    final bool drawsAllowed = eventProvider.activeEvent?.drawsAllowed ?? false;
    final String? currentUid = FirebaseAuth.instance.currentUser?.uid;
    // A floating-teams row is one player, so it renders like singles.
    final bool isDoubles =
        eventProvider.isDoubles && !eventProvider.isFloatingTeams;
    final Map<String, List<String>> teamMembers = {};
    if (isDoubles) {
      for (final p in eventProvider.players) {
        final String? key = p.pairId ?? p.uid;
        if (key == null || key.isEmpty) continue;
        teamMembers.putIfAbsent(key, () => []);
        final String name = (p.displayName ?? p.uid ?? 'Unknown').trim();
        if (name.isNotEmpty) {
          teamMembers[key]!.add(name);
        }
      }
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ResultsTableHeader(
          playerLabel: isDoubles ? 'Team' : 'Player',
          scoreLabel: drawsAllowed ? 'Pts' : 'Wins',
          showStatus: showStatus,
        ),
        for (final p in orderedPlayers)
          _row(
            context,
            eventProvider,
            player: p,
            rank: basePositions[p.uid],
            wins: points[p.uid] ?? 0,
            hits: hits[p.uid] ?? 0,
            attempts: attempts[p.uid] ?? 0,
            showStatus: showStatus,
            status: liveStatus[p.uid],
            nameLines: isDoubles
                ? eventProvider.teamNameLines(
                    teamMembers[p.uid] ?? const [],
                    pairId: p.uid,
                  )
                : null,
            membersLine: isDoubles && eventProvider.pairNameForId(p.uid) != null
                ? _memberLineForTeam(teamMembers[p.uid] ?? const [])
                : null,
            division: !eventProvider.divisionsEnabled
                ? null
                : isDoubles
                ? eventProvider.pairDivisionForId(p.uid)
                : eventProvider.effectiveDivisionForPlayer(p),
            highlight: p.uid != null && p.uid == currentUid,
          ),
      ],
    );
  }

  Widget _row(
    BuildContext context,
    LeagueEventProvider eventProvider, {
    required LeaguePlayer player,
    required int? rank,
    required int wins,
    required int hits,
    required int attempts,
    required bool showStatus,
    required CornholeLiveStatus? status,
    required List<String>? nameLines,
    required String? membersLine,
    required String? division,
    required bool highlight,
  }) {
    final double? hitPct = attempts > 0 ? (100.0 * hits / attempts) : null;
    return ResultsRowTile(
      tileKey: ValueKey('cornhole-${player.uid}'),
      position: rank,
      positionColor: _podiumColor(rank),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final String line
              in nameLines ?? [player.displayName ?? 'Unknown'])
            AppText.body(
              line,
              fontWeight: FontWeight.bold,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ResultsDivisionBadge(division: division),
          if (membersLine != null)
            AppText.bodySmall(membersLine, color: context.appColors.textMuted),
        ],
      ),
      showStatus: showStatus,
      statusColor: switch (status) {
        CornholeLiveStatus.leading => context.appColors.success,
        CornholeLiveStatus.behind => context.appColors.error,
        CornholeLiveStatus.level => context.appColors.primary,
        CornholeLiveStatus.notStarted => context.appColors.textMuted,
        null => null,
      },
      percentLabel: hitPct == null ? '–' : '${hitPct.round()}%',
      scoreLabel: '$wins',
      highlight: highlight,
      onTap: player.uid == null
          ? null
          : () => _showPlayerMatchesBottomSheet(context, eventProvider, player),
    );
  }

  /// Gold, silver and bronze for the top three places.
  Color? _podiumColor(int? rank) {
    switch (rank) {
      case 1:
        return const Color.fromARGB(255, 215, 161, 0);
      case 2:
        return const Color.fromARGB(255, 127, 137, 142);
      case 3:
        return const Color.fromARGB(255, 154, 126, 35);
      default:
        return null;
    }
  }

  String _sortOptionLabel(CornholeLeaderboardSort sort) {
    switch (sort) {
      case CornholeLeaderboardSort.position:
        return 'Position';
      case CornholeLeaderboardSort.hitPct:
        return 'Hit%';
    }
  }

  String _memberLineForTeam(List<String> members) {
    if (members.isEmpty) return 'TBD';
    if (members.length == 1) return '${members.first} single';
    return '${members[0]} / ${members[1]}';
  }

  void _showPlayerMatchesBottomSheet(
    BuildContext context,
    LeagueEventProvider eventProvider,
    LeaguePlayer player,
  ) {
    final String? playerUid = player.uid?.toString();
    if (playerUid == null || playerUid.isEmpty) {
      return;
    }

    final List<_PlayerMatchDetails> playerMatches = [];
    final Map<String, _MemberHitStat> memberStats = {};
    final bool isTeamView =
        eventProvider.isDoubles && !eventProvider.isFloatingTeams;
    final List<LeaguePlayer> teamMembers = isTeamView
        ? eventProvider.players.where((p) => p.pairId == playerUid).toList()
        : const [];
    final entries = eventProvider.matchesPerRound.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));

    /// A side belongs to this row when it is the row's entrant, or, with
    /// floating teams, when the row's player was one of its members that round.
    bool sideBelongsToRow(Map<String, dynamic> side) {
      if (side['uid']?.toString() == playerUid) return true;
      final Object? members = side['members'];
      if (members is! List) return false;
      return members.any((m) => m is Map && m['uid']?.toString() == playerUid);
    }

    for (final entry in entries) {
      final round = entry.key;
      for (final match in entry.value) {
        if (sideBelongsToRow(match.player1) ||
            sideBelongsToRow(match.player2)) {
          playerMatches.add(_PlayerMatchDetails(round: round, match: match));
        }
        if (isTeamView) {
          _accumulateMemberStats(match.player1['members'], memberStats);
          _accumulateMemberStats(match.player2['members'], memberStats);
        }
      }
    }

    playerMatches.sort((a, b) {
      final int roundCompare = b.round.compareTo(a.round);
      if (roundCompare != 0) return roundCompare;
      return -CornholeMatch.compareByNumberThenId(a.match, b.match);
    });

    // Cornhole rates after every match, so the newest rated match carries the
    // rating the player sits on and the deltas add up to the event's movement.
    int? ratingAfter;
    int? ratingDelta;
    for (final _PlayerMatchDetails info in playerMatches) {
      final CornholeMatchRatingChange? change = info.match.ratingChangeFor(
        playerUid,
      );
      if (change == null) continue;
      ratingAfter ??= change.newRating;
      ratingDelta = (ratingDelta ?? 0) + change.delta;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) {
        return FractionallySizedBox(
          heightFactor: 0.9,
          child: Container(
            decoration: BoxDecoration(
              color: context.appColors.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const VerticalGap.medium(),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: context.appColors.onSurface,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AppText.heading2(
                              player.displayName ?? 'Unknown player',
                            ),
                            const VerticalGap.tiny(),
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    playerMatches.isEmpty
                                        ? 'No matches yet'
                                        : '${playerMatches.length} ${playerMatches.length == 1 ? 'match' : 'matches'}',
                                    overflow: TextOverflow.ellipsis,
                                    style: context.appText.bodySmall.copyWith(
                                      color: context.appColors.onSurface,
                                    ),
                                  ),
                                ),
                                PlayerRatingLabel(
                                  uid: playerUid,
                                  rating: ratingAfter,
                                  delta: ratingDelta,
                                  compact: false,
                                  wrap: (context, child) => Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      AppText.bodySmall(
                                        ' • ',
                                        color: context.appColors.textMuted,
                                      ),
                                      child,
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            // Flag and PDGA number get their own line under
                            // the matches and rating, as on a putting card.
                            if (PlayerIdentityTokens.hasAny(player)) ...[
                              const VerticalGap.tiny(),
                              PlayerIdentityTokens(player: player),
                            ],
                            if (isTeamView && teamMembers.isNotEmpty) ...[
                              const VerticalGap.tiny(),
                              ...teamMembers.map((member) {
                                final String name =
                                    member.displayName ?? 'Unknown';
                                final _MemberHitStat? stat =
                                    memberStats[member.uid];
                                final String pctLabel =
                                    (stat == null || stat.attempts <= 0)
                                    ? '-'
                                    : '${stat.pct}%';
                                return Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          '$name • $pctLabel',
                                          overflow: TextOverflow.ellipsis,
                                          style: context.appText.bodySmall
                                              .copyWith(
                                                color: context
                                                    .appColors
                                                    .onSurface
                                                    .withValues(alpha: 0.8),
                                              ),
                                        ),
                                      ),
                                      if (PlayerIdentityTokens.hasAny(
                                        member,
                                      )) ...[
                                        const HorizontalGap.small(),
                                        PlayerIdentityTokens(player: member),
                                      ],
                                    ],
                                  ),
                                );
                              }),
                            ],
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(sheetContext).maybePop(),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: playerMatches.isEmpty
                      ? Center(
                          child: AppText.bodySmall('No matches to show yet.'),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.only(
                            left: 12,
                            right: 12,
                            top: 12,
                            bottom: 24,
                          ),
                          itemBuilder: (context, index) {
                            final info = playerMatches[index];
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                  child: Text(
                                    'Round ${info.round + 1}',
                                    style: context.appText.bodySmall.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: context.appColors.onSurface,
                                    ),
                                  ),
                                ),
                                const VerticalGap.small(),
                                MatchCard(match: info.match),
                              ],
                            );
                          },
                          separatorBuilder: (_, __) =>
                              const VerticalGap.medium(),
                          itemCount: playerMatches.length,
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _accumulateMemberStats(
    dynamic membersRaw,
    Map<String, _MemberHitStat> out,
  ) {
    if (membersRaw is! List) return;
    for (final m in membersRaw) {
      if (m is! Map) continue;
      final Map<String, dynamic> member = Map<String, dynamic>.from(m);
      final String uid = member['uid']?.toString() ?? '';
      if (uid.isEmpty) continue;
      final List<dynamic> sequences =
          (member['sequences'] as List<dynamic>?) ?? const [];
      if (sequences.isEmpty) continue;
      int hits = 0;
      for (final s in sequences) {
        hits += int.tryParse('$s') ?? 0;
      }
      final int attempts = sequences.length * 2;
      final _MemberHitStat stat = out.putIfAbsent(uid, () => _MemberHitStat());
      stat.hits += hits;
      stat.attempts += attempts;
    }
  }
}

class _MemberHitStat {
  int hits = 0;
  int attempts = 0;
  int get pct => attempts <= 0 ? 0 : ((hits / attempts) * 100).round();
}

class _PlayerMatchDetails {
  final int round;
  final CornholeMatch match;

  _PlayerMatchDetails({required this.round, required this.match});
}
