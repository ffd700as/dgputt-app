import 'dart:math' as math;

import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/models/round.dart';
import 'package:dgputt/screens/league/views/event/views/register_score/components/first_last_putts.dart';
import 'package:dgputt/services/league/stations/stations_stats_round.dart';

/// One player's round of a Stations format, played alone.
///
/// Holds what was entered and the clock. Every rule (who is out, which
/// station is next, what counts) comes from [FormatConfig], so a game plays
/// the same here as in an event.
class CustomGameSession {
  CustomGameSession(this.format, {int Function()? now, math.Random? random})
    : config = format.unrolled,
      _now = now ?? (() => DateTime.now().millisecondsSinceEpoch),
      _random = random ?? math.Random();

  /// The game as the player set it up.
  final FormatConfig format;

  /// The game as it is played: the stations of every round in a row.
  final FormatConfig config;
  final int Function() _now;
  final math.Random _random;

  /// Random distances drawn so far. Kept when a station is taken back, so
  /// undoing isn't a way to get another distance.
  final Map<({int sequence, int station}), int> _drawn = {};

  /// Distances the player chose, by sequence.
  final Map<int, int> _chosen = {};

  final List<int> _hits = [];
  final List<int> _putts = [];
  final List<int> _masks = [];

  /// Each station's share of the clock. Can be longer than [played]: with
  /// the clock stopped, a station taken back keeps the time it had.
  final List<int> _times = [];
  int _bankedMs = 0;
  int? _startedAt;

  List<int> get hits => List.unmodifiable(_hits);
  List<int> get putts => List.unmodifiable(_putts);

  /// Stations (or attempts) entered so far.
  int get played => _hits.length;
  int get made => _hits.fold(0, (a, b) => a + b);
  int get taken => _putts.fold(0, (a, b) => a + b);
  int get missed => taken - made;

  /// Nothing entered and no clock running, so nothing is lost by leaving.
  bool get isFresh => played == 0 && clockMs == 0 && !running;

  /// There is something for [undo] to take back.
  bool get canUndo => !isFresh || _chosen.containsKey(played);

  /// Where the player stands when stations repeat; null when every station is
  /// played once.
  TargetProgress? get progress => config.isCyclingRound
      ? config.targetProgress(
          _hits,
          _putts,
          madeMasks: _masks,
          endAt: config.timeLimitEndAt(_times, clockMs),
        )
      : null;

  bool get finished => progress?.complete ?? played >= config.stations.length;

  int get points =>
      progress?.points ?? config.roundPoints(_hits, madeMasks: _masks);

  /// Station (0-based) to putt from now, or the last one played when the
  /// round is over.
  int get stationIndex => config.ownStationAt(_hits, _putts, _sequence);

  /// The station to putt from now, with its distance for this time.
  StationDef get station => stationAt(_sequence);

  /// The station putted from at [sequence], one played or the current one. A
  /// random distance is drawn anew every time a station is putted at. One the
  /// player chooses is open until they have, see [needsDistance].
  StationDef stationAt(int sequence) {
    final index = config.ownStationAt(_hits, _putts, sequence);
    final station = config.perPlayerStation
        ? config.stations[index]
        : config.stationAtSequence(sequence);
    if (station.choosesDistance) {
      final chosen = _chosen[sequence];
      return chosen == null
          ? station
          : station.copyWith(distanceIndex: chosen, choosesDistance: false);
    }
    if (!station.isRandom) return station;
    final min = station.distanceIndex!;
    return station.copyWith(
      distanceIndex: _drawn.putIfAbsent((
        sequence: sequence,
        station: index,
      ), () => min + _random.nextInt(station.maxDistanceIndex! - min + 1)),
      maxDistanceIndex: null,
    );
  }

  /// The player has to choose the distance before anything else.
  bool get needsDistance => !finished && station.choosesDistance;

  void chooseDistance(int distanceIndex) {
    if (needsDistance) _chosen[_sequence] = distanceIndex;
  }

  /// Number of the station being putted at, from 1.
  int get stationNumber => stationIndex % stationsPerRound + 1;

  int get _sequence => finished && played > 0 ? played - 1 : played;

  /// Lap being played, from 1.
  int get lap => config.lapForSequence(_sequence);

  /// First sequence of the current lap.
  int get lapStart => (lap - 1) * config.stations.length;

  /// Times all the stations are played through.
  int get rounds => format.playedRounds;

  /// Stations in one round.
  int get stationsPerRound => format.stations.length;

  /// Round being played, from 1.
  int get round => _sequence ~/ stationsPerRound + 1;

  /// First sequence of the current round.
  int get roundStart => (round - 1) * stationsPerRound;

  /// Putts to take now.
  int get puttsNow {
    if (config.isExactTarget) {
      final walk = config.exactWalk([
        (hits: _hits, putts: _putts, masks: _masks),
      ]);
      return walk.nextPutts;
    }
    if (config.isLosePutts) return livesLeft;
    return station.putts;
  }

  /// Survival: lives left.
  int get livesLeft => math.max(0, config.lives - (progress?.misses ?? 0));

  /// Lives [hits] of [puttsNow] would cost.
  int livesLost(int hits) => math.min(livesLeft, puttsNow - hits);

  /// The first and last putt decide points here, so the player marks them.
  StationPointsRules? get puttOrderRules {
    if (config.onePointPerHit || config.isTimeLimit) return null;
    final rules = station.points;
    return rules.needsPuttOrder && puttsNow > 1 ? rules : null;
  }

  /// Why [hits] can't go with the marked putts, or null when it can.
  String? problemWith(int hits, FirstLastPutts marked) {
    final rules = puttOrderRules;
    return rules == null
        ? null
        : marked.problem(
            askFirst: rules.firstBonus.enabled,
            askLast: rules.lastBonus.enabled,
            hits: hits,
            putts: puttsNow,
          );
  }

  /// Enters [hits] of [puttsNow].
  void enter(
    int hits, {
    FirstLastPutts marked = const FirstLastPutts(first: false, last: false),
  }) {
    final putts = puttsNow;
    _add(
      hits: hits,
      putts: putts,
      mask: marked.toMask(hits: hits, putts: putts),
    );
  }

  /// Survival where the putts are made in the end: enters [misses] on the
  /// way. When they cost the last life, [made] is how many went in first.
  void enterMisses(int misses, {int made = 0}) {
    final out = misses >= livesLeft;
    final hits = out ? made : station.putts;
    _add(hits: hits, putts: hits + math.min(misses, livesLeft), mask: 0);
  }

  void _add({required int hits, required int putts, required int mask}) {
    if (finished || needsDistance) return;
    if (config.isTimed) _bankStation();
    _hits.add(hits);
    _putts.add(putts);
    _masks.add(mask);
  }

  /// Takes back the last thing done: a clock started for this station, the
  /// distance chosen for it, or else the station before.
  void undo() {
    if (config.isTimed && _clockIsForThisStation) {
      _bankedMs = 0;
      _startedAt = null;
      return;
    }
    if (_chosen.remove(played) != null) return;
    if (played == 0) return;
    _hits.removeLast();
    _putts.removeLast();
    _masks.removeLast();
    if (!config.isTimed) return;
    if (config.isContinuousTime) {
      if (running) _dropLeftoverTimes();
    } else {
      // The station has its time; only the hits are entered again.
      _bankedMs = _times.removeLast();
    }
  }

  bool get _clockIsForThisStation =>
      (running || _bankedMs > 0) && (!config.isContinuousTime || played == 0);

  // --- Clock -----------------------------------------------------------------

  bool get running => _startedAt != null;

  /// What the clock shows: the whole round on one clock, else this station.
  int get clockMs {
    final started = _startedAt;
    final int ms = started == null
        ? _bankedMs
        : _bankedMs + math.max(0, _now() - started);
    return config.isTimeLimit ? math.min(ms, config.timeLimitMs) : ms;
  }

  /// Time putted so far, without penalties.
  int get timeMs => config.isContinuousTime
      ? clockMs
      : _times.fold(0, (a, b) => a + b) + clockMs;

  /// The result of a timed round: [timeMs] plus the penalty for misses.
  int get resultMs => config.adjustedTimeMs(timeMs, missed);

  int get penaltySeconds => missed * config.effectiveMissPenaltySeconds;

  /// Time each played station took.
  int? timeAt(int sequence) =>
      sequence < played && sequence < _times.length ? _times[sequence] : null;

  bool get timeIsUp => config.isTimeLimit && clockMs >= config.timeLimitMs;

  /// The clock has to be started before anything is entered.
  bool get needsStart =>
      config.isTimed && !finished && !running && clockMs == 0;

  /// The clock has to be stopped before the hits are entered: at every
  /// station when each has its own clock, else at the last one.
  bool get needsStop =>
      running &&
      !config.isTimeLimit &&
      (!config.isContinuousTime || played == config.stations.length - 1);

  /// One clock can be paused between stations.
  bool get canPause => config.isContinuousTime && !finished && !timeIsUp;

  /// Paused between stations. A station being entered again after the clock
  /// was stopped isn't: it already has its time.
  bool get paused =>
      canPause &&
      !running &&
      clockMs > 0 &&
      _times.length <= played &&
      (config.isTimeLimit || played < config.stations.length - 1);

  void startClock() {
    if (running || finished || timeIsUp) return;
    _dropLeftoverTimes();
    _startedAt = _now();
  }

  /// Stops or pauses the clock, keeping the time so far.
  void stopClock() {
    _bankedMs = clockMs;
    _startedAt = null;
  }

  void _dropLeftoverTimes() {
    if (_times.length > played) _times.removeRange(played, _times.length);
  }

  void _bankStation() {
    if (!config.isContinuousTime) {
      stopClock();
      _times.add(_bankedMs);
      _bankedMs = 0;
      return;
    }
    if (_times.length > played) return;
    final before = _times.fold(0, (a, b) => a + b);
    _times.add(math.max(0, clockMs - before));
  }

  // --- Result ----------------------------------------------------------------

  /// The round as the statistics store it.
  StationsStatsRound? get statsRound => StationsStatsRound.from(
    cfg: format,
    round: Round(
      hitsPerSequence: _hits,
      puttsPerSequence: _putts,
      madePerSequence:
          !config.onePointPerHit &&
              config.stations.any((s) => s.points.needsPuttOrder)
          ? List<int>.of(_masks)
          : null,
    ),
    roundIndex: 0,
    progress: progress,
    timeMs: config.isTimeRound || config.isScoreTiesOnTime ? timeMs : null,
    distances: config.stations.any((s) => s.hasOpenDistance)
        ? [for (int i = 0; i < played; i++) stationAt(i).distanceIndex!]
        : null,
  );
}
