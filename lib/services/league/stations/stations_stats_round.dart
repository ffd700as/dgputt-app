import 'dart:math';

import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/round.dart';
import 'package:dgputt/models/station_variant.dart';

/// A player's Stations event round, turned into a round for their personal
/// statistics.
class StationsStatsRound {
  const StationsStatsRound({
    required this.game,
    required this.score,
    required this.hits,
    required this.putts,
    required this.hitsPerDst,
    required this.puttsPerDst,
    required this.incomplete,
    required this.details,
  });

  /// Tag that keeps a round's putts in the totals but leaves it out of the
  /// statistics (and the personal best) of its game.
  static const String incompleteTag = 'Incomplete';

  /// Field on the stored round that holds [details].
  static const String detailsField = 'stations';

  /// Win condition and variant, e.g. `stations_target0a1b2c3d4e5`.
  final String game;

  /// The result the win condition ranks on: points, stations played, whole
  /// seconds or putts. Statistics average it, so it is always a whole number.
  final int score;

  /// Putts made, not points.
  final int hits;
  final int putts;
  final List<int> hitsPerDst;
  final List<int> puttsPerDst;

  /// No result to compare with other rounds of the variant: the target or
  /// the end of the Gauntlet wasn't reached, the round was cut short, or the
  /// result is a team's.
  final bool incomplete;

  /// The format as it was played, and the round station by station.
  final Map<String, Object?> details;

  /// Builds the statistics round for [round], played to [cfg].
  ///
  /// [progress] is where the round ended for the player, for the win
  /// conditions that end on their own station; null when every station is
  /// played once. [timeMs] is a timed round's time without penalties.
  /// [teamResult] is set when a doubles team shared the result, [cutShort]
  /// when a bracket match ended before the player's own round did.
  /// [distances] is the distance putted from at each sequence, for a game
  /// that draws them at random or lets the player choose.
  ///
  /// Null when the format doesn't save to statistics or nothing was putted.
  static StationsStatsRound? from({
    required FormatConfig cfg,
    required Round round,
    required int roundIndex,
    TargetProgress? progress,
    int? timeMs,
    bool teamResult = false,
    bool cutShort = false,
    List<int>? distances,
  }) {
    final FormatConfig format = cfg;
    cfg = cfg.unrolled;
    if (!cfg.savesToStats) return null;

    final List<int> allHits = _ints(round.hitsPerSequence);
    final List<int> allPutts = _ints(round.puttsPerSequence);
    // Nothing past the player's last station counts.
    final int played = min(
      progress?.entered ?? cfg.stations.length,
      allPutts.length,
    );

    final List<int> hitsPerDst = List<int>.filled(
      FormatConfig.standardDistanceCount,
      0,
    );
    final List<int> puttsPerDst = List<int>.filled(
      FormatConfig.standardDistanceCount,
      0,
    );
    final List<int> hitsAt = <int>[];
    final List<int> puttsAt = <int>[];
    int hits = 0;
    int putts = 0;
    for (int s = 0; s < played; s++) {
      final int p = max(0, allPutts[s]);
      final int h = (s < allHits.length ? allHits[s] : 0).clamp(0, p);
      hitsAt.add(h);
      puttsAt.add(p);
      hits += h;
      putts += p;
      final int dst = distances?[s] ?? _distanceAt(cfg, allHits, allPutts, s);
      hitsPerDst[dst] += h;
      puttsPerDst[dst] += p;
    }
    if (putts == 0) return null;

    final int points =
        progress?.points ??
        cfg.roundPoints(hitsAt, madeMasks: round.madePerSequence);
    final int? resultMs = timeMs == null
        ? null
        : cfg.adjustedTimeMs(timeMs, putts - hits);
    final bool needsFinish =
        cfg.roundEnd == RoundEnd.targetScore ||
        cfg.roundEnd == RoundEnd.gauntlet;
    // Survival ends for everyone once one player is left, who could have
    // gone on.
    final bool stillIn =
        cfg.isHorse &&
        progress != null &&
        !progress.eliminated &&
        progress.entered < cfg.maxSequences;

    return StationsStatsRound(
      game: StationVariant.gameKeyFor(cfg),
      score: switch (cfg.roundEnd) {
        RoundEnd.allStations => points,
        RoundEnd.targetScore || RoundEnd.survival => played,
        RoundEnd.time => ((resultMs ?? 0) / 1000).round(),
        RoundEnd.gauntlet => putts,
      },
      hits: hits,
      putts: putts,
      hitsPerDst: hitsPerDst,
      puttsPerDst: puttsPerDst,
      incomplete:
          teamResult ||
          cutShort ||
          stillIn ||
          (needsFinish && !(progress?.reached ?? false)),
      details: <String, Object?>{
        'variantId': StationVariant.idFor(cfg),
        'name': cfg.name,
        'format': format.toJson(),
        'roundIndex': roundIndex,
        'points': points,
        'stationsPlayed': played,
        'hitsPerSequence': hitsAt,
        'puttsPerSequence': puttsAt,
        'distancePerSequence': ?distances?.sublist(0, played),
        if (round.madePerSequence != null)
          'madePerSequence': round.madePerSequence,
        'timeMs': ?timeMs,
        'resultMs': ?resultMs,
        if (teamResult) 'teamResult': true,
      },
    );
  }

  /// Standard distance putted from at sequence [s]. Increasing Survival can
  /// step past the list, where players stay at the longest distance.
  static int _distanceAt(
    FormatConfig cfg,
    List<int> hits,
    List<int> putts,
    int s,
  ) {
    final StationDef station = cfg.perPlayerStation
        ? cfg.stations[cfg.ownStationAt(hits, putts, s)]
        : cfg.stationAtSequence(s);
    return min(station.distanceIndex!, FormatConfig.standardDistanceCount - 1);
  }

  static List<int> _ints(List<dynamic>? raw) => <int>[
    for (final dynamic v in raw ?? const <dynamic>[]) (v as num?)?.toInt() ?? 0,
  ];
}
