/// Play time for one event round, stored at `roundTimes/{roundIndex}`.
///
/// [elapsedMs] holds the time banked while the round was running. While the
/// round is running, [runningSince] is the epoch millisecond it last resumed,
/// and the time since then is added on top. [ended] is set once the round is
/// saved or the next round is created, after which the timer never restarts.
class RoundTimer {
  const RoundTimer({this.elapsedMs = 0, this.runningSince, this.ended = false});

  final int elapsedMs;
  final int? runningSince;
  final bool ended;

  bool get isRunning => runningSince != null;

  Duration elapsedAt(DateTime now) {
    final int since = runningSince ?? now.millisecondsSinceEpoch;
    final int running = (now.millisecondsSinceEpoch - since).clamp(0, 1 << 62);
    return Duration(milliseconds: elapsedMs + running);
  }

  RoundTimer started(DateTime now) => RoundTimer(
    elapsedMs: elapsedMs,
    runningSince: now.millisecondsSinceEpoch,
  );

  RoundTimer stopped(DateTime now, {bool end = false}) =>
      RoundTimer(elapsedMs: elapsedAt(now).inMilliseconds, ended: ended || end);

  factory RoundTimer.fromJson(Map<dynamic, dynamic> json) => RoundTimer(
    elapsedMs: (json['elapsedMs'] as num?)?.toInt() ?? 0,
    runningSince: (json['runningSince'] as num?)?.toInt(),
    ended: json['ended'] == true,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'elapsedMs': elapsedMs,
    'runningSince': runningSince,
    'ended': ended,
  };
}
