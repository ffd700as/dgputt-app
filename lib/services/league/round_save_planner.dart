import 'dart:math';

import 'package:dgputt/models/round.dart';

/// What saving one player's round writes, worked out from the stored round.
class RoundSavePlan {
  const RoundSavePlan({
    required this.data,
    required this.round,
    required this.hits,
    required this.putts,
    required this.dns,
    required this.dnf,
  });

  /// The whole round node to store: the stored one with the save applied.
  final Map<String, Object?> data;

  /// The round as it was stored before the save.
  final Round round;
  final int hits;
  final int putts;
  final bool dns;
  final bool dnf;
}

/// Plans the save of [stored], a round exactly as the database holds it now.
///
/// Never hand this a round held in memory. A phone can show an old copy of
/// the event (an open dialog, a lost connection), and saving from that copy
/// wipes scores entered since. Returns null when there is nothing to save:
/// the round is missing, or someone already saved it.
///
/// [stationCount] is null for formats that keep their per-station lists as
/// they are. [isComplete] replaces the [requiredPutts] check for rounds that
/// end on their own station. [roundTimeMs] is given for timed rounds only.
RoundSavePlan? planRoundSave(
  Object? stored, {
  required int? stationCount,
  required bool keepExtraStations,
  required int requiredPutts,
  required int Function(List<int> hits, List<int>? madeMasks) pointsFor,
  bool Function(Round round)? isComplete,
  int Function(Round round)? roundTimeMs,
}) {
  if (stored is! Map) return null;
  final Map<String, Object?> data = <String, Object?>{
    for (final MapEntry<dynamic, dynamic> e in stored.entries)
      e.key.toString(): e.value,
  };
  final Round round = Round.fromJson(Map<String, dynamic>.from(data));
  if (round.finished ?? false) return null;

  List<int> hitsPerStation = List<int>.from(round.hitsPerSequence ?? const []);
  List<int> puttsPerStation = List<int>.from(
    round.puttsPerSequence ?? const [],
  );
  if (stationCount != null) {
    // The station count can change during an event. A target round runs past
    // the last station, so it keeps its extra laps.
    final int length = keepExtraStations
        ? max(stationCount, max(hitsPerStation.length, puttsPerStation.length))
        : stationCount;
    hitsPerStation = _withLength(hitsPerStation, length);
    puttsPerStation = _withLength(puttsPerStation, length);
  }

  final int hits = pointsFor(hitsPerStation, round.madePerSequence);
  final int putts = puttsPerStation.fold<int>(0, (a, b) => a + b);
  final bool dns = putts == 0;
  final bool dnf =
      !dns && (isComplete != null ? !isComplete(round) : putts < requiredPutts);

  data.addAll(<String, Object?>{
    'hits': hits,
    'putts': putts,
    'finished': true,
    'hitsPerSequence': hitsPerStation,
    'puttsPerSequence': puttsPerStation,
    'dns': dns,
    'dnf': dnf,
  });

  // Saving is the Confirm that fixes a timed round's time. It stays locked
  // even if scores are edited later.
  if (roundTimeMs != null && round.timeTotalMs == null) {
    data['timeTotalMs'] = roundTimeMs(round);
    data.remove('timerStartedAt');
    data.remove('timeBankedMs');
  }

  return RoundSavePlan(
    data: data,
    round: round,
    hits: hits,
    putts: putts,
    dns: dns,
    dnf: dnf,
  );
}

List<int> _withLength(List<int> values, int length) =>
    List<int>.generate(length, (int i) => i < values.length ? values[i] : 0);
