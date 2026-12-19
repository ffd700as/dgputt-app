import 'package:dgputt/models/round.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class ResultsCardRoundDetailsTable extends StatefulWidget {
  final List<Round> rounds;
  final bool total;
  final int tabIndex;

  const ResultsCardRoundDetailsTable({
    super.key,
    required this.rounds,
    required this.total,
    required this.tabIndex,
  });

  @override
  State<ResultsCardRoundDetailsTable> createState() =>
      _ResultsCardRoundDetailsTableState();
}

class _ResultsCardRoundDetailsTableState
    extends State<ResultsCardRoundDetailsTable> {
  List<String?> dst = [];

  // Ensure list has at least len elements (zero-pad)
  List<int> _ensureLen(List<int>? src, int len) {
    final List<int> base = List<int>.from(src ?? const <int>[]);
    if (base.length >= len) return base;
    return base..addAll(List<int>.filled(len - base.length, 0));
  }

  List<int>? _asIntList(dynamic source) {
    if (source is List) {
      return List<int>.from(source);
    }
    return null;
  }

  int _sum(List<int> items) {
    return items.fold<int>(0, (sum, e) => sum + e);
  }

  @override
  void didChangeDependencies() {
    SettingsProvider settings = Provider.of<SettingsProvider>(
      context,
      listen: false,
    );
    dst = settings.dst;
    super.didChangeDependencies();
  }

  @override
  Widget build(BuildContext context) {
    final lep = Provider.of<LeagueEventProvider>(context, listen: false);
    final bool isStations = lep.eventFormat == EventFormat.stations;
    final bool compact =
        lep.eventFormat == EventFormat.stormputt ||
        (lep.isDoubles && lep.eventFormat == EventFormat.stations);

    int stationCount = 6; // default for legacy formats
    if (isStations) {
      // Rounds can play different stations: room for the most.
      stationCount = lep.maxStationsCount;
    }
    // Columns to show: one per station, or in a target round one per
    // station played, laps included.
    final int columnCount = isStations && lep.isTargetRound
        ? _playedColumns(lep, stationCount)
        : stationCount;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 0),
      width: double.infinity,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Fixed Round column
                    DataTableTheme(
                      data: DataTableThemeData(
                        horizontalMargin: compact ? 4 : 8,
                        columnSpacing: 0,
                        dataRowMinHeight: compact ? 28 : 36,
                        dataRowMaxHeight: compact ? 32 : 42,
                      ),
                      child: DataTable(
                        columnSpacing: 0,
                        dataRowMinHeight: compact ? 28 : 36,
                        dataRowMaxHeight: compact ? 32 : 42,
                        columns: [
                          DataColumn(
                            label: SizedBox(
                              width: compact ? 34 : 40,
                              child: Text(
                                'Round',
                                textAlign: TextAlign.center,
                                style: context.appText.bodySmall
                                    .copyWith(fontWeight: FontWeight.bold)
                                    .copyWith(fontSize: compact ? 11 : null)
                                    .copyWith(color: context.appColors.surface),
                              ),
                            ),
                          ),
                        ],
                        rows: List<DataRow>.generate(
                          widget.rounds.length,
                          (i) => DataRow(
                            color: WidgetStateProperty.resolveWith<Color?>((
                              states,
                            ) {
                              final Round round = widget.rounds[i];
                              final bool finished = round.finished ?? false;
                              final bool dns = round.dns ?? false;
                              final bool dnf = lep.isRoundDnf(round);
                              if (!widget.total &&
                                  i == widget.tabIndex - 1 &&
                                  widget.rounds.length > 1) {
                                return context.appColors.primary.withValues(
                                  alpha: 0.4,
                                );
                              }
                              if (dnf || dns) {
                                return context.appColors.errorMuted;
                              }
                              if (finished) {
                                return context.appColors.successMutedStrong;
                              }
                              return context.appColors.surface;
                            }),
                            cells: [
                              DataCell(
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 2.0,
                                    vertical: 2.0,
                                  ),
                                  child: SizedBox(
                                    width: compact ? 34 : 40,
                                    child: Text(
                                      '${i + 1}',
                                      textAlign: TextAlign.center,
                                      style: context.appText.bodySmall.copyWith(
                                        fontWeight: FontWeight.bold,
                                        fontSize: compact ? 11 : null,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Middle section - scroll only for Stations events
                    Expanded(
                      child: isStations
                          ? (columnCount > 6
                                ? SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    physics: const ClampingScrollPhysics(),
                                    child: SingleChildScrollView(
                                      scrollDirection: Axis.vertical,
                                      physics: const ClampingScrollPhysics(),
                                      child: ConstrainedBox(
                                        constraints: BoxConstraints(
                                          minWidth: constraints.maxWidth,
                                        ),
                                        child: _buildStationsTable(
                                          true,
                                          columnCount,
                                          compact: compact,
                                        ),
                                      ),
                                    ),
                                  )
                                : SingleChildScrollView(
                                    scrollDirection: Axis.vertical,
                                    physics: const ClampingScrollPhysics(),
                                    child: ConstrainedBox(
                                      constraints: BoxConstraints(
                                        minWidth: constraints.maxWidth,
                                      ),
                                      child: _buildStationsTable(
                                        true,
                                        columnCount,
                                        compact: compact,
                                      ),
                                    ),
                                  ))
                          : _buildStationsTable(
                              false,
                              stationCount,
                              compact: compact,
                            ),
                    ),

                    // Fixed Hits and % columns
                    DataTableTheme(
                      data: DataTableThemeData(
                        horizontalMargin: compact ? 4 : 6,
                        columnSpacing: compact ? 2 : 4,
                        dataRowMinHeight: compact ? 28 : 30,
                        dataRowMaxHeight: compact ? 32 : 36,
                      ),
                      child: DataTable(
                        columnSpacing: compact ? 2 : 4,
                        dataRowMinHeight: compact ? 28 : 36,
                        dataRowMaxHeight: compact ? 32 : 42,
                        dividerThickness: 0,
                        columns: [
                          DataColumn(
                            label: Text(
                              lep.isTimeRound
                                  ? 'Time'
                                  : lep.isHorseRound
                                  ? lep.survivalScoreHeader
                                  : lep.isGauntletRound
                                  ? 'Putts'
                                  : 'Score',
                              style: context.appText.bodySmall
                                  .copyWith(fontWeight: FontWeight.bold)
                                  .copyWith(fontSize: compact ? 11 : null)
                                  .copyWith(color: context.appColors.surface),
                            ),
                          ),
                          DataColumn(
                            label: Text(
                              // Survival: the letters or lives next to the
                              // score. Time: the score, next to the time.
                              lep.isHorseRound
                                  ? lep.horseColumnLabel
                                  : lep.showsScoreInPercentColumn
                                  ? 'Score'
                                  : '%',
                              style: context.appText.bodySmall
                                  .copyWith(fontWeight: FontWeight.bold)
                                  .copyWith(fontSize: compact ? 11 : null)
                                  .copyWith(color: context.appColors.surface),
                            ),
                          ),
                        ],
                        rows: List<DataRow>.generate(widget.rounds.length, (i) {
                          final Round round = widget.rounds[i];
                          final bool finished = round.finished ?? false;
                          final bool dns = round.dns ?? false;
                          final bool dnf = lep.isRoundDnf(round);

                          int totalHits = 0;
                          int totalPutts = 0;
                          int rawHitsForPercent = 0;
                          if (isStations) {
                            // Stations: source of truth is per-sequence
                            final List<int> hitsPerSeq = _ensureLen(
                              lep.countedPerStation(
                                round,
                                round.hitsPerSequence,
                              ),
                              columnCount,
                            );
                            final List<int> puttsPerSeq = _ensureLen(
                              lep.countedPerStation(
                                round,
                                round.puttsPerSequence,
                              ),
                              columnCount,
                            );
                            rawHitsForPercent = _sum(hitsPerSeq);
                            // Exact target: the putts and overshooting go
                            // by the (team's) points, which the round's
                            // progress has.
                            totalHits = lep.inRound(
                              i,
                              () => lep.exactTargetScoring
                                  ? lep.roundPointsFor(round)
                                  : lep.weightedStationsScore(
                                      hitsPerSeq,
                                      round.madePerSequence,
                                    ),
                            );
                            totalPutts = _sum(puttsPerSeq);
                          } else {
                            // Legacy: keep per-distance totals
                            final List<int> hitsPerDst =
                                _asIntList(round.hitsPerDst) ?? const <int>[];
                            final List<int> puttsPerDst =
                                _asIntList(round.puttsPerDst) ?? const <int>[];
                            totalHits = hitsPerDst.isNotEmpty
                                ? hitsPerDst.reduce((a, b) => a + b)
                                : 0;
                            totalPutts = puttsPerDst.isNotEmpty
                                ? puttsPerDst.reduce((a, b) => a + b)
                                : 0;
                            rawHitsForPercent = totalHits;
                          }
                          final double roundPercent = totalPutts != 0
                              ? (rawHitsForPercent / totalPutts) * 100
                              : 0;

                          return DataRow(
                            color: WidgetStateProperty.resolveWith<Color?>((
                              states,
                            ) {
                              if (!widget.total &&
                                  i == widget.tabIndex - 1 &&
                                  widget.rounds.length > 1) {
                                return context.appColors.primary.withValues(
                                  alpha: 0.4,
                                );
                              }
                              if (dnf || dns) {
                                return context.appColors.errorMuted;
                              }
                              if (finished) {
                                return context.appColors.successMutedStrong;
                              }
                              return context.appColors.surface;
                            }),
                            cells: [
                              DataCell(
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 2.0,
                                    vertical: 2.0,
                                  ),
                                  child: Text(
                                    dns
                                        ? 'DNS'
                                        : totalPutts == 0
                                        ? '-'
                                        : dnf
                                        ? 'DNF'
                                        : lep.isTimeRound
                                        ? lep.timeLabel(
                                            [round],
                                            total: false,
                                            tabIndex: 1,
                                          )
                                        : lep.isHorseRound
                                        ? lep.survivalScoreLabel(
                                            [
                                              [round],
                                            ],
                                            total: false,
                                            tabIndex: 1,
                                            points: totalHits,
                                            standardLabels: [
                                              for (final d in dst) d ?? '',
                                            ],
                                          )
                                        : lep.isGauntletRound
                                        ? lep.gauntletPuttsLabel(
                                            [
                                              [round],
                                            ],
                                            total: false,
                                            tabIndex: 1,
                                          )
                                        : '$totalHits',
                                    style: context.appText.bodySmall
                                        .copyWith(fontWeight: FontWeight.bold)
                                        .copyWith(fontSize: compact ? 11 : null)
                                        .copyWith(
                                          color: dns || dnf
                                              ? context.appColors.error
                                              : context.appColors.textPrimary,
                                        ),
                                  ),
                                ),
                              ),
                              DataCell(
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4.0,
                                    vertical: 2.0,
                                  ),
                                  child: Text(
                                    (totalPutts == 0 || dnf || dns)
                                        ? '-'
                                        : lep.isHorseRound
                                        ? lep.horseLettersLabel(
                                            [round],
                                            total: false,
                                            tabIndex: 1,
                                          )
                                        : lep.showsScoreInPercentColumn
                                        // Time: the putts made, from the
                                        // hits.
                                        ? '$rawHitsForPercent'
                                        : '${roundPercent.toStringAsFixed(0)}%',
                                    style: context.appText.bodySmall.copyWith(
                                      fontWeight: FontWeight.bold,
                                      fontSize: compact ? 11 : null,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        }),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  /// Columns for a target round: the furthest station any of these rounds
  /// played (at least one lap), so repeats of S1, S2 ... all show.
  int _playedColumns(LeagueEventProvider lep, int stationsPerLap) {
    int count = stationsPerLap;
    for (final Round round in widget.rounds) {
      // Only stations up to the round's end station count.
      final List<int> putts = lep.countedPerStation(
        round,
        round.puttsPerSequence,
      );
      for (int i = putts.length - 1; i >= 0; i--) {
        if (putts[i] > 0) {
          if (i + 1 > count) count = i + 1;
          break;
        }
      }
    }
    return count;
  }

  Widget _buildStationsTable(
    bool isStations,
    int stationCount, {
    required bool compact,
  }) {
    return DataTableTheme(
      data: DataTableThemeData(
        horizontalMargin: 0,
        columnSpacing: compact ? 1 : 2,
        dataRowMinHeight: compact ? 28 : 30,
        dataRowMaxHeight: compact ? 32 : 36,
      ),
      child: DataTable(
        columnSpacing: compact ? 10 : 18,
        dataRowMinHeight: compact ? 28 : 36,
        dataRowMaxHeight: compact ? 32 : 42,
        columns: <DataColumn>[
          for (int i = 1; i <= (isStations ? stationCount : 6); i++)
            DataColumn(
              label: Text(
                // Numbered in the order played: S1, S2 ... even when a
                // target round repeats the same stations.
                // Gauntlet and Score by makes: a column per attempt.
                isStations
                    ? (Provider.of<LeagueEventProvider>(
                            context,
                            listen: false,
                          ).ownStationRound
                          ? 'A$i'
                          : 'S$i')
                    : (dst.length > i ? dst[i]! : ''),
                style: context.appText.bodySmall
                    .copyWith(fontWeight: FontWeight.bold)
                    .copyWith(fontSize: compact ? 11 : null),
              ),
            ),
        ],
        rows: List<DataRow>.generate(widget.rounds.length, (i) {
          final Round round = widget.rounds[i];
          final bool finished = round.finished ?? false;
          final bool dns = round.dns ?? false;
          final bool dnf = Provider.of<LeagueEventProvider>(
            context,
            listen: false,
          ).isRoundDnf(round);

          // Prepare data sources
          // Cut at the round's end station in a target round, so later
          // entries show as '-' and don't count.
          final LeagueEventProvider lep = Provider.of<LeagueEventProvider>(
            context,
            listen: false,
          );
          final List<int> hitsPerSeq = isStations
              ? _ensureLen(
                  lep.countedPerStation(round, round.hitsPerSequence),
                  stationCount,
                )
              : const <int>[];
          final List<int> puttsPerSeq = isStations
              ? _ensureLen(
                  lep.countedPerStation(round, round.puttsPerSequence),
                  stationCount,
                )
              : const <int>[];

          final List<int> hitsPerDst = !isStations
              ? (_asIntList(round.hitsPerDst) ?? const <int>[])
              : const <int>[];
          final List<int> puttsPerDst = !isStations
              ? (_asIntList(round.puttsPerDst) ?? const <int>[])
              : const <int>[];

          return DataRow(
            color: WidgetStateProperty.resolveWith<Color?>((states) {
              if (!widget.total &&
                  i == widget.tabIndex - 1 &&
                  widget.rounds.length > 1) {
                return context.appColors.primary.withValues(alpha: 0.4);
              }
              if (dnf || dns) {
                return context.appColors.error.withValues(alpha: 0.3);
              }
              if (finished) {
                return context.appColors.success.withValues(alpha: 0.3);
              }
              return context.appColors.surface;
            }),
            cells: <DataCell>[
              for (int s = 1; s <= (isStations ? stationCount : 6); s++)
                DataCell(
                  Text(
                    () {
                      if (isStations) {
                        final int idx =
                            s - 1; // per-sequence is 0-based per station
                        final int putts = (idx < puttsPerSeq.length)
                            ? puttsPerSeq[idx]
                            : 0;
                        final int hits = (idx < hitsPerSeq.length)
                            ? hitsPerSeq[idx]
                            : 0;
                        return putts == 0 ? '-' : '$hits';
                      } else {
                        // Legacy per-distance kept as-is (note: arrays may include leading total slot)
                        final int idx =
                            s; // existing code assumes slot 0 is total
                        final int putts = (idx < puttsPerDst.length)
                            ? puttsPerDst[idx]
                            : 0;
                        final int hits = (idx < hitsPerDst.length)
                            ? hitsPerDst[idx]
                            : 0;
                        return putts == 0 ? '-' : '$hits';
                      }
                    }(),
                    style: context.appText.bodySmall.copyWith(
                      fontSize: compact ? 11 : null,
                    ),
                  ),
                ),
            ],
          );
        }),
      ),
    );
  }
}
