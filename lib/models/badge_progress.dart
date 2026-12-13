/// Where a player stands on a badge's ladder.
///
/// One shape serves every badge: a list of thresholds on something counted -
/// rounds of a game, putts of a career - and a level for each threshold passed.
/// Level 0 is where everyone starts and is not yet a badge earned, so a ladder
/// of ten thresholds runs 0 to 10, and level 10 is the end of it.
class BadgeProgress {
  const BadgeProgress({
    required this.level,
    required this.value,
    required this.levelStart,
    required this.nextLevelAt,
    required this.maxLevel,
  });

  /// The position [value] earns on [thresholds] - the counts that unlock
  /// levels 1, 2, 3, …, in ascending order.
  factory BadgeProgress.on(List<int> thresholds, int value) {
    var level = 0;
    var levelStart = 0;
    int? nextLevelAt = thresholds.isEmpty ? null : thresholds.first;
    for (var i = 0; i < thresholds.length; i++) {
      if (value < thresholds[i]) break;
      level = i + 1;
      levelStart = thresholds[i];
      nextLevelAt = i + 1 < thresholds.length ? thresholds[i + 1] : null;
    }
    return BadgeProgress(
      level: level,
      value: value,
      levelStart: levelStart,
      nextLevelAt: nextLevelAt,
      maxLevel: thresholds.length,
    );
  }

  /// 0-based level: one per threshold passed, so level 0 means the first is
  /// still ahead.
  final int level;

  /// What has been counted so far - rounds, or putts on the career badge.
  final int value;

  /// The count at which the current level started.
  final int levelStart;

  /// The count that unlocks the next level; null at the top of the ladder.
  final int? nextLevelAt;

  /// The top of the ladder. The badge draws one rim mark per level, so this is
  /// also how many marks a full badge carries.
  final int maxLevel;

  /// Whether anything has been counted at all.
  bool get started => value > 0;

  /// Whether the first level has been reached - the point at which the badge
  /// is a badge. Below it there is nothing to wear and nothing to share, and
  /// the disc is drawn grey.
  bool get earned => level > 0;

  /// The top of the ladder, which the badge marks with a design of its own.
  bool get mastered => nextLevelAt == null;

  /// How much more is needed for the next level; null once [mastered].
  int? get toNext => nextLevelAt == null ? null : nextLevelAt! - value;

  /// 0..1 through the current level.
  double get progress {
    final next = nextLevelAt;
    if (next == null || next <= levelStart) return 1;
    return ((value - levelStart) / (next - levelStart)).clamp(0.0, 1.0);
  }
}
