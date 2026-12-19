import 'package:dgputt/models/round.dart';
import 'package:dgputt/services/league/round_save_planner.dart';
import 'package:flutter_test/flutter_test.dart';

Map<Object?, Object?> _stored({
  List<int> hits = const [0, 0, 0],
  List<int> putts = const [0, 0, 0],
  bool finished = false,
  Map<String, Object?> extra = const {},
}) => <Object?, Object?>{
  'uid': 'a',
  'group': 2,
  'hits': 0,
  'putts': 0,
  'finished': finished,
  'hitsPerSequence': hits,
  'puttsPerSequence': putts,
  ...extra,
};

RoundSavePlan? _plan(
  Object? stored, {
  int? stationCount = 3,
  bool keepExtraStations = false,
  bool Function(Round)? isComplete,
  int Function(Round)? roundTimeMs,
}) => planRoundSave(
  stored,
  stationCount: stationCount,
  keepExtraStations: keepExtraStations,
  requiredPutts: 9,
  pointsFor: (hits, _) => hits.fold(0, (a, b) => a + b),
  isComplete: isComplete,
  roundTimeMs: roundTimeMs,
);

void main() {
  test('saves the stored scores and keeps the other fields', () {
    final plan = _plan(_stored(hits: [1, 2, 3], putts: [3, 3, 3]))!;
    expect(plan.data['hitsPerSequence'], [1, 2, 3]);
    expect(plan.data['hits'], 6);
    expect(plan.data['putts'], 9);
    expect(plan.data['finished'], true);
    expect(plan.data['dns'], false);
    expect(plan.data['dnf'], false);
    expect(plan.data['group'], 2);
  });

  test('a save rerun on newer data keeps the scores entered meanwhile', () {
    // What a transaction does when this phone's copy turns out to be old.
    final old = _plan(_stored())!;
    final rerun = _plan(_stored(hits: [1, 2, 3], putts: [3, 3, 3]))!;
    expect(old.dns, true);
    expect(rerun.dns, false);
    expect(rerun.data['hitsPerSequence'], [1, 2, 3]);
  });

  test('leaves a round somebody already saved alone', () {
    expect(_plan(_stored(finished: true)), isNull);
  });

  test('does nothing for a missing round', () {
    expect(_plan(null), isNull);
  });

  test('no putts is DNS, some putts is DNF', () {
    final none = _plan(_stored())!;
    expect((none.dns, none.dnf), (true, false));
    final some = _plan(_stored(hits: [2, 0, 0], putts: [3, 0, 0]))!;
    expect((some.dns, some.dnf), (false, true));
  });

  test('three misses at every station is a played round, not DNS', () {
    final plan = _plan(_stored(putts: [3, 3, 3]))!;
    expect((plan.hits, plan.dns, plan.dnf), (0, false, false));
  });

  test('pads trimmed lists to the station count', () {
    final plan = _plan(_stored(hits: [2], putts: [3]))!;
    expect(plan.data['hitsPerSequence'], [2, 0, 0]);
    expect(plan.data['puttsPerSequence'], [3, 0, 0]);
  });

  test('a target round keeps extra laps and ends on its own station', () {
    final plan = _plan(
      _stored(hits: [1, 1, 1, 2], putts: [1, 1, 1, 2]),
      keepExtraStations: true,
      isComplete: (_) => true,
    )!;
    expect(plan.data['hitsPerSequence'], [1, 1, 1, 2]);
    expect(plan.dnf, false);
  });

  test('a timed round locks its time once', () {
    final running = _plan(
      _stored(extra: {'timerStartedAt': 5, 'timeBankedMs': 7}),
      roundTimeMs: (_) => 1234,
    )!;
    expect(running.data['timeTotalMs'], 1234);
    expect(running.data.containsKey('timerStartedAt'), false);
    expect(running.data.containsKey('timeBankedMs'), false);

    final locked = _plan(
      _stored(extra: {'timeTotalMs': 99}),
      roundTimeMs: (_) => 1234,
    )!;
    expect(locked.data['timeTotalMs'], 99);
  });
}
