import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/round.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/league/views/event/views/results/components/results_card.dart';
import 'package:dgputt/screens/league/views/event/views/results/components/results_division_badge.dart';
import 'package:dgputt/screens/league/views/event/views/results/components/results_row_tile.dart';
import 'package:dgputt/screens/league/views/event/views/results/components/results_table_header.dart';
import 'package:dgputt/utils/color_tools.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:implicitly_animated_reorderable_list_2/implicitly_animated_reorderable_list_2.dart';
import 'package:implicitly_animated_reorderable_list_2/transitions.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:provider/provider.dart';

class Results extends StatefulWidget {
  final LeagueEventProvider value;
  final bool total;
  final int tabIndex;

  const Results({
    super.key,
    required this.value,
    required this.total,
    required this.tabIndex,
  });

  @override
  State<Results> createState() => _ResultsState();
}

class _PairEntry {
  final String id;
  final List<LeaguePlayer> members;

  _PairEntry({required this.id, required this.members});
}

class _ResultsState extends State<Results> {
  final Map<String, bool> _expandedTiles = {};
  final Map<String, bool> _expandedPairTiles = {};

  List<_PairEntry> _buildPairs(List<LeaguePlayer> players) {
    final Map<String, _PairEntry> pairs = {};
    for (final p in players) {
      final String pid = (p.pairId != null && p.pairId!.isNotEmpty)
          ? p.pairId!
          : 'solo:${p.uid ?? p.displayName ?? 'unknown'}';
      final entry = pairs.putIfAbsent(
        pid,
        () => _PairEntry(id: pid, members: []),
      );
      entry.members.add(p);
    }
    return pairs.values.toList();
  }

  /// A player's points, or with [rank] their sort key (in a target round,
  /// fewest stations to the target first, then points).
  int _scoreHitsForPlayer(
    LeaguePlayer p,
    bool total,
    int dataRoundIndex, {
    bool rank = false,
  }) {
    int value(Round r) =>
        rank ? widget.value.roundRankValue(r) : widget.value.roundPointsFor(r);
    if (total) {
      return p.rounds?.fold<int>(0, (sum, r) => sum + value(r)) ?? 0;
    }
    final rs = p.rounds;
    if (rs == null || dataRoundIndex < 0 || dataRoundIndex >= rs.length) {
      return 0;
    }
    return value(rs[dataRoundIndex]);
  }

  int _rawHitsForRound(Round round, bool isStations, int stationCount) {
    if (!isStations) return round.hits ?? 0;
    // Target round: nothing after the round's end station counts.
    if (widget.value.isTargetRound) return widget.value.countedHitsFor(round);
    final List<int> hitsPerSeq = List<int>.from(
      round.hitsPerSequence ?? const <int>[],
    );
    if (hitsPerSeq.length < stationCount) {
      hitsPerSeq.addAll(List<int>.filled(stationCount - hitsPerSeq.length, 0));
    }
    return hitsPerSeq.fold<int>(0, (sum, e) => sum + e);
  }

  int _rawHitsForPlayer(
    LeaguePlayer p,
    bool total,
    int dataRoundIndex,
    bool isStations,
    int stationCount,
  ) {
    final rs = p.rounds ?? const <Round>[];
    if (total) {
      return rs.fold<int>(
        0,
        (sum, r) => sum + _rawHitsForRound(r, isStations, stationCount),
      );
    }
    if (dataRoundIndex < 0 || dataRoundIndex >= rs.length) return 0;
    return _rawHitsForRound(rs[dataRoundIndex], isStations, stationCount);
  }

  int _puttsForPlayer(LeaguePlayer p, bool total, int dataRoundIndex) {
    final lep = widget.value;
    if (total) {
      return p.rounds?.fold<int>(0, (sum, r) => sum + lep.countedPuttsFor(r)) ??
          0;
    }
    final rs = p.rounds;
    if (rs == null || dataRoundIndex < 0 || dataRoundIndex >= rs.length) {
      return 0;
    }
    return lep.countedPuttsFor(rs[dataRoundIndex]);
  }

  int _pairScoreHits(
    _PairEntry entry,
    bool total,
    int dataRoundIndex, {
    bool doubleSoloTeam = false,
    bool rank = false,
  }) {
    int totalHits = 0;
    for (final p in entry.members) {
      totalHits += _scoreHitsForPlayer(p, total, dataRoundIndex, rank: rank);
    }
    if (doubleSoloTeam && entry.members.length == 1) {
      return totalHits * 2;
    }
    return totalHits;
  }

  int _pairRawHits(
    _PairEntry entry,
    bool total,
    int dataRoundIndex,
    bool isStations,
    int stationCount,
    bool doubleSoloTeam,
  ) {
    int totalHits = 0;
    for (final p in entry.members) {
      totalHits += _rawHitsForPlayer(
        p,
        total,
        dataRoundIndex,
        isStations,
        stationCount,
      );
    }
    if (doubleSoloTeam && entry.members.length == 1) {
      return totalHits * 2;
    }
    return totalHits;
  }

  int _pairPutts(
    _PairEntry entry,
    bool total,
    int dataRoundIndex, {
    bool doubleSoloTeam = false,
  }) {
    int totalPutts = 0;
    for (final p in entry.members) {
      totalPutts += _puttsForPlayer(p, total, dataRoundIndex);
    }
    if (doubleSoloTeam && entry.members.length == 1) {
      return totalPutts * 2;
    }
    return totalPutts;
  }

  List<int> _calculatePairPositions(
    List<_PairEntry> pairs,
    bool total,
    int dataRoundIndex, {
    bool doubleSoloTeam = false,
  }) {
    final List<MapEntry<int, int>> scores = pairs.asMap().entries.map((entry) {
      final int score = _pairScoreHits(
        entry.value,
        total,
        dataRoundIndex,
        doubleSoloTeam: doubleSoloTeam,
        rank: true,
      );
      return MapEntry(entry.key, score);
    }).toList();

    scores.sort((a, b) => b.value.compareTo(a.value));

    final List<int> positions = List<int>.filled(pairs.length, 0);
    int currentPosition = 1;
    for (int i = 0; i < scores.length; i++) {
      if (i > 0 && scores[i].value == scores[i - 1].value) {
        positions[scores[i].key] = positions[scores[i - 1].key];
      } else {
        positions[scores[i].key] = currentPosition;
      }
      currentPosition++;
    }
    return positions;
  }

  /// The dot for a row: yellow while a member is mid-round, grey while one has
  /// a round still to start, nothing once their rounds are done.
  Color? _liveColor(
    BuildContext context,
    Iterable<LeaguePlayer> members,
    bool total,
    int dataRoundIndex,
  ) {
    bool ongoing = false;
    bool notStarted = false;
    for (final LeaguePlayer p in members) {
      final List<Round> rs = p.rounds ?? const <Round>[];
      final Round? round = total
          ? rs.where((r) => _isOpen(r)).firstOrNull
          : (dataRoundIndex >= 0 && dataRoundIndex < rs.length
                ? rs[dataRoundIndex]
                : null);
      if (round == null || !_isOpen(round)) continue;
      if ((round.putts ?? 0) > 0) {
        ongoing = true;
      } else {
        notStarted = true;
      }
    }
    if (ongoing) return context.appColors.primary;
    if (notStarted) return context.appColors.textMuted;
    return null;
  }

  bool _isOpen(Round r) =>
      !(r.finished ?? false) && !(r.dns ?? false) && !(r.dnf ?? false);

  List<String> _pairNameLines(_PairEntry entry) {
    return widget.value.teamNameLines(
      entry.members.map((p) => p.displayName ?? p.uid ?? 'Unknown').toList(),
      pairId: entry.id,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Removed isFlexEvent, now use allowsGrouping directly.
    List<LeaguePlayer> players = List<LeaguePlayer>.from(
      widget.value.divisionFilteredPlayers,
    );

    // Map UI tabIndex to data round index
    final int dataRoundIndex = widget.value.rounds > 1
        ? (widget.tabIndex - 1)
        : 0;

    if (!widget.total) {
      players.sort((a, b) {
        final int totalHitsA =
            (a.rounds != null && a.rounds!.length > dataRoundIndex)
            ? widget.value.roundRankValue(a.rounds![dataRoundIndex])
            : 0;
        final int totalHitsB =
            (b.rounds != null && b.rounds!.length > dataRoundIndex)
            ? widget.value.roundRankValue(b.rounds![dataRoundIndex])
            : 0;
        return totalHitsB.compareTo(totalHitsA);
      });
    } else {
      players.sort((a, b) {
        int totalHitsA =
            a.rounds?.fold(
              0,
              (sum, round) => sum! + widget.value.roundRankValue(round),
            ) ??
            0;
        int totalHitsB =
            b.rounds?.fold(
              0,
              (sum, round) => sum! + widget.value.roundRankValue(round),
            ) ??
            0;
        return totalHitsB.compareTo(totalHitsA);
      });
    }
    final bool eventOver = widget.value.eventState == EventState.finished;
    final bool showStatus =
        !eventOver &&
        players.any(
          (p) => _liveColor(context, [p], widget.total, dataRoundIndex) != null,
        );
    LeaguePlayer? user;
    final List<int> positions = widget.value.calculatePositions(
      players,
      widget.total,
      widget.tabIndex,
    );
    final Map<String, int> positionsByUid = {};
    for (int i = 0; i < players.length; i++) {
      final String? uid = players[i].uid;
      if (uid == null) continue;
      positionsByUid[uid] = positions[i];
    }
    if (widget.value.registered) {
      try {
        user = players.firstWhere(
          (player) => player.uid == FirebaseAuth.instance.currentUser!.uid,
        );
      } catch (_) {}
    }

    final int helperIndex = dataRoundIndex;
    const String allDivisionsOption = '__ALL__';
    final List<String> divisionOptions = <String>[
      allDivisionsOption,
      ...widget.value.divisions,
    ];
    final String selectedDivision =
        widget.value.selectedDivisionFilter ?? allDivisionsOption;
    final bool showDivisionFilter =
        widget.value.divisionsEnabled &&
        widget.value.divisions.isNotEmpty &&
        divisionOptions.isNotEmpty;

    // Initialize expansion state for new players
    for (var player in players) {
      if (!_expandedTiles.containsKey(player.uid)) {
        _expandedTiles[player.uid!] = false;
      }
    }
    final lep = widget.value;
    final bool isStations = lep.eventFormat == EventFormat.stations;
    final bool isStormputt = lep.eventFormat == EventFormat.stormputt;
    final bool doubleSoloTeam = lep.isDoubles && (isStations || isStormputt);
    final int stationCount = isStations
        ? (lep.activeEvent?.formatConfig?.stations.length ?? 0)
        : 0;

    final bool hasPairs = players.any(
      (p) => (p.pairId != null && p.pairId!.isNotEmpty),
    );
    final List<_PairEntry> pairs = hasPairs ? _buildPairs(players) : [];
    if (hasPairs) {
      pairs.sort(
        (a, b) =>
            _pairScoreHits(
              b,
              widget.total,
              dataRoundIndex,
              doubleSoloTeam: doubleSoloTeam,
              rank: true,
            ).compareTo(
              _pairScoreHits(
                a,
                widget.total,
                dataRoundIndex,
                rank: true,
                doubleSoloTeam: doubleSoloTeam,
              ),
            ),
      );
    }
    final List<int> pairPositions = hasPairs
        ? _calculatePairPositions(
            pairs,
            widget.total,
            dataRoundIndex,
            doubleSoloTeam: doubleSoloTeam,
          )
        : [];
    for (final pair in pairs) {
      if (!_expandedPairTiles.containsKey(pair.id)) {
        _expandedPairTiles[pair.id] = false;
      }
    }
    return Column(
      children: [
        (widget.value.activeEvent?.allowsGrouping == true || showDivisionFilter)
            ? Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if ((widget.tabIndex > 0 && !widget.value.finished) ||
                      widget.value.rounds == 1)
                    (user != null)
                        ? Row(
                            children: [
                              AppText.bodySmall(
                                // A single-round event has no Total tab, so
                                // its only tab is tabIndex 1 and the round
                                // comes from helperIndex, not the tab.
                                'Group R${helperIndex + 1}:',
                                fontWeight: FontWeight.bold,
                              ),
                              Container(
                                width: 25,
                                height: 25,
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(50),
                                  color: getColorForGroup(
                                    user.rounds![helperIndex].group!,
                                  ),
                                ),
                                child: Text(
                                  (user.rounds != null &&
                                          user.rounds!.length > helperIndex)
                                      ? (user.rounds![helperIndex].group == 0
                                            ? '-'
                                            : '${user.rounds![helperIndex].group}')
                                      : '-',
                                  style: context.appText.bodySmall
                                      .copyWith(
                                        fontWeight: FontWeight.bold,
                                        color: context.appColors.onSecondary,
                                      )
                                      .copyWith(fontSize: 14),
                                ),
                              ),
                            ],
                          )
                        : const HorizontalGap.tiny()
                  else
                    const SizedBox.shrink(),
                  Row(
                    children: [
                      if ((widget.tabIndex > 0 && !widget.value.finished) ||
                          widget.value.rounds == 1)
                        Container(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          height: 40,
                          child: TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: context.appColors.textPrimary,
                              overlayColor:
                                  context.appColors.surfaceMutedStrong,
                            ),
                            onPressed:
                                widget.value.activeEvent?.allowsGrouping == true
                                ? () => widget.value.displayGroupsToggle()
                                : null,
                            label: AppText.bodySmall(
                              widget.value.displayGroups
                                  ? 'Hide Groups'
                                  : 'Show Groups',
                              fontWeight: FontWeight.bold,
                            ),
                            icon: Icon(
                              widget.value.displayGroups
                                  ? Icons.group_off
                                  : Icons.group,
                              color: context.appColors.textPrimary,
                              size: widget.value.displayGroups ? 20 : 24,
                            ),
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
                                widget.value.setDivisionFilter(null);
                              } else {
                                widget.value.setDivisionFilter(value);
                              }
                            },
                            items: divisionOptions
                                .map(
                                  (code) => DropdownMenuItem<String>(
                                    value: code,
                                    child: AppText.bodySmall(
                                      code == allDivisionsOption ? 'All' : code,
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
              )
            : const VerticalGap.tiny(),
        if (players.isNotEmpty)
          ResultsTableHeader(
            playerLabel: hasPairs ? 'Team' : 'Player',
            scoreLabel: widget.value.isTimeRound
                ? 'Time'
                : widget.value.isHorseRound
                ? widget.value.survivalScoreHeader
                : widget.value.isGauntletRound
                ? 'Putts'
                : 'Score',
            // Survival: the letters or lives next to the score. Time: the
            // time fills the score column, so the score goes here.
            percentLabel: widget.value.isHorseRound
                ? widget.value.horseColumnLabel
                : widget.value.showsScoreInPercentColumn
                ? 'Score'
                : 'Hit%',
            widePercent: widget.value.isHorseRound,
            wideScore:
                widget.value.isTimeRound || widget.value.isScoreTiesOnTime,
            showStatus: showStatus,
          ),
        Expanded(
          child: hasPairs
              ? ImplicitlyAnimatedList<_PairEntry>(
                  items: pairs,
                  areItemsTheSame: (oldItem, newItem) =>
                      oldItem.id == newItem.id,
                  insertDuration: const Duration(milliseconds: 600),
                  removeDuration: const Duration(milliseconds: 600),
                  itemBuilder: (context, animation, pair, index) {
                    final int scoreHits = _pairScoreHits(
                      pair,
                      widget.total,
                      dataRoundIndex,
                      doubleSoloTeam: doubleSoloTeam,
                    );
                    final int totalPutts = _pairPutts(
                      pair,
                      widget.total,
                      dataRoundIndex,
                      doubleSoloTeam: doubleSoloTeam,
                    );
                    final int rawHits = _pairRawHits(
                      pair,
                      widget.total,
                      dataRoundIndex,
                      isStations,
                      stationCount,
                      doubleSoloTeam,
                    );
                    return SizeFadeTransition(
                      animation: animation,
                      curve: Curves.easeInOut,
                      child: _PairResultsTile(
                        pair: pair,
                        nameLines: _pairNameLines(pair),
                        position: index < pairPositions.length
                            ? pairPositions[index]
                            : 0,
                        totalHits: scoreHits,
                        totalPutts: totalPutts,
                        rawHits: rawHits,
                        tabIndex: widget.tabIndex,
                        total: widget.total,
                        isExpanded: _expandedPairTiles[pair.id] ?? false,
                        onExpansionChanged: (bool expanded) {
                          setState(() {
                            _expandedPairTiles[pair.id] = expanded;
                          });
                        },
                        positionsByUid: positionsByUid,
                        showStatus: showStatus,
                        statusColor: showStatus
                            ? _liveColor(
                                context,
                                pair.members,
                                widget.total,
                                dataRoundIndex,
                              )
                            : null,
                      ),
                    );
                  },
                )
              : ImplicitlyAnimatedList<LeaguePlayer>(
                  items: players,
                  areItemsTheSame: (oldItem, newItem) =>
                      oldItem.uid == newItem.uid,
                  insertDuration: const Duration(milliseconds: 600),
                  removeDuration: const Duration(milliseconds: 600),
                  itemBuilder: (context, animation, player, index) {
                    return SizeFadeTransition(
                      animation: animation,
                      curve: Curves.easeInOut,
                      child: ResultsCard(
                        player: player,
                        index: index,
                        total: widget.total,
                        tabIndex: widget.tabIndex,
                        position: index < positions.length
                            ? positions[index]
                            : 0,
                        showStatus: showStatus,
                        statusColor: showStatus
                            ? _liveColor(
                                context,
                                [player],
                                widget.total,
                                dataRoundIndex,
                              )
                            : null,
                        isExpanded: _expandedTiles[player.uid] ?? false,
                        onExpansionChanged: (bool expanded) {
                          setState(() {
                            _expandedTiles[player.uid!] = expanded;
                          });
                        },
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _PairResultsTile extends StatelessWidget {
  final _PairEntry pair;
  final List<String> nameLines;
  final int position;
  final int totalHits;
  final int totalPutts;
  final int rawHits;
  final int tabIndex;
  final bool total;
  final bool isExpanded;
  final ValueChanged<bool> onExpansionChanged;
  final Map<String, int> positionsByUid;
  final bool showStatus;
  final Color? statusColor;

  const _PairResultsTile({
    required this.pair,
    required this.nameLines,
    required this.position,
    required this.totalHits,
    required this.totalPutts,
    required this.rawHits,
    required this.tabIndex,
    required this.total,
    required this.isExpanded,
    required this.onExpansionChanged,
    required this.positionsByUid,
    required this.showStatus,
    required this.statusColor,
  });

  bool _pairHasCurrentUser() {
    final String uid = FirebaseAuth.instance.currentUser!.uid;
    return pair.members.any((p) => p.uid == uid);
  }

  int _teamGroupNumber(LeagueEventProvider lep) {
    final int roundIndex = lep.rounds == 1 ? 0 : tabIndex - 1;
    final Set<int> groups = {};
    for (final member in pair.members) {
      final rounds = member.rounds;
      if (rounds == null || roundIndex < 0 || roundIndex >= rounds.length) {
        continue;
      }
      final int? groupNo = rounds[roundIndex].group;
      if (groupNo != null) {
        groups.add(groupNo);
      }
    }
    if (groups.length == 1) return groups.first;
    return 0;
  }

  /// The team's time, with penalties: its members' times added up; a
  /// one-player team counts double.
  int _teamTimeMs(LeagueEventProvider lep) =>
      (pair.members.length == 1 ? 2 : 1) *
      pair.members.fold<int>(0, (sum, m) {
        final List<Round> rs = m.rounds ?? const <Round>[];
        if (total) {
          return sum +
              rs.fold<int>(0, (a, r) => a + lep.roundAdjustedTimeMs(r));
        }
        return (tabIndex >= 1 && tabIndex <= rs.length)
            ? sum + lep.roundAdjustedTimeMs(rs[tabIndex - 1])
            : sum;
      });

  @override
  Widget build(BuildContext context) {
    final double totalPercent = totalPutts > 0
        ? (rawHits / totalPutts) * 100
        : 0;
    final lep = context.read<LeagueEventProvider>();
    final bool isStations = lep.eventFormat == EventFormat.stations;
    final bool isStormputt = lep.eventFormat == EventFormat.stormputt;
    final bool showGroupBadge =
        lep.isDoubles &&
        lep.displayGroups &&
        lep.activeEvent?.allowsGrouping == true &&
        (isStations || isStormputt) &&
        (tabIndex != 0 || lep.rounds == 1);
    final int groupNo = showGroupBadge ? _teamGroupNumber(lep) : 0;
    final String? division = lep.divisionsEnabled
        ? lep.pairDivisionForId(pair.id)
        : null;
    return ResultsRowTile(
      tileKey: ValueKey('pair-${pair.id}'),
      position: position,
      content: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final String line in nameLines)
                  AppText.body(
                    line,
                    fontWeight: FontWeight.bold,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ResultsDivisionBadge(division: division),
              ],
            ),
          ),
          if (showGroupBadge)
            Container(
              height: 25,
              width: 25,
              margin: const EdgeInsets.only(left: 8),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: (groupNo > 0)
                    ? getColorForGroup(groupNo)
                    : context.appColors.surface,
                borderRadius: BorderRadius.circular(50),
              ),
              child: FittedBox(
                child: AppText.body(
                  groupNo == 0 ? '-' : '$groupNo',
                  fontWeight: FontWeight.bold,
                  color: (groupNo > 0)
                      ? context.appColors.textOnSecondary
                      : context.appColors.surface,
                ),
              ),
            ),
        ],
      ),
      // Survival: the team shares its letters or lives, so any member's
      // count is the team's. Time: the putts made, from the hits (see
      // ResultsCard).
      percentLabel: lep.isHorseRound
          ? (pair.members.isEmpty
                ? '–'
                : lep.horseLettersLabel(
                    pair.members.first.rounds ?? const <Round>[],
                    total: total,
                    tabIndex: tabIndex,
                  ))
          : lep.showsScoreInPercentColumn
          ? '$rawHits'
          : '${totalPercent.toStringAsFixed(0)}%',
      // Room for the letters.
      widePercent: lep.isHorseRound,
      wideScore: lep.isTimeRound || lep.isScoreTiesOnTime,
      // Score settled on time: the team's time under its score.
      scoreSubLabel: lep.isScoreTiesOnTime
          ? LeagueEventProvider.formatTime(_teamTimeMs(lep))
          : null,
      // Time: the team's times added up; a one-player team counts double.
      scoreLabel: lep.isTimeRound
          ? LeagueEventProvider.formatTime(_teamTimeMs(lep))
          // Survival: the team's score; with increasing distance, the
          // furthest distance a member reached.
          : lep.isHorseRound
          ? lep.survivalScoreLabel(
              [for (final m in pair.members) m.rounds ?? const <Round>[]],
              total: total,
              tabIndex: tabIndex,
              points: totalHits,
              standardLabels: context.read<SettingsProvider>().dst,
            )
          // Gauntlet: the team's putts added up.
          : lep.isGauntletRound
          ? lep.gauntletPuttsLabel(
              [for (final m in pair.members) m.rounds ?? const <Round>[]],
              total: total,
              tabIndex: tabIndex,
            )
          : '$totalHits',
      showStatus: showStatus,
      statusColor: statusColor,
      highlight: _pairHasCurrentUser(),
      verticalPadding: 4,
      childrenPadding: const EdgeInsets.only(bottom: 6),
      isExpanded: isExpanded,
      onExpansionChanged: onExpansionChanged,
      children: [
        Padding(
          padding: context.appDimensions.paddingMedium,
          child: ResultsTableHeader(
            compact: true,
            scoreLabel: lep.isTimeRound
                ? 'Time'
                : lep.isHorseRound
                ? lep.survivalScoreHeader
                : lep.isGauntletRound
                ? 'Putts'
                : 'Score',
            percentLabel: lep.isHorseRound
                ? lep.horseColumnLabel
                : lep.showsScoreInPercentColumn
                ? 'Score'
                : 'Hit%',
            widePercent: lep.isHorseRound,
            wideScore: lep.isTimeRound || lep.isScoreTiesOnTime,
          ),
        ),
        for (final member in pair.members)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Container(
              decoration: BoxDecoration(
                color: context.appColors.background,
                borderRadius: BorderRadius.circular(8),
              ),
              child: ResultsCard(
                player: member,
                index: 0,
                total: total,
                tabIndex: tabIndex,
                position: positionsByUid[member.uid] ?? 0,
                isExpanded: false,
                onExpansionChanged: (_) {},
                compact: true,
              ),
            ),
          ),
      ],
    );
  }
}
