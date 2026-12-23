/// How much data a Stats chart needs before it says something. A chart with
/// less is left out rather than drawn from a handful of putts.
class ChartThresholds {
  const ChartThresholds._();

  /// Progress over time: two events are only a line between two points.
  static const int progressEvents = 3;

  /// Progress over all seasons: each point is a season's worth of putts, so
  /// two already show a change.
  static const int progressSeasons = 2;

  /// Score distribution: with fewer, most scores have been played once.
  static const int distributionRounds = 10;

  /// Hits per distance: putts in all.
  static const int distancePutts = 30;

  /// Hit percentage of one set, or of a compared player from one distance.
  static const int pointPutts = 10;

  /// Hits per set: sets with enough putts.
  static const int sets = 3;

  /// How many sets, from the first, have enough putts in [puttsPerSet].
  ///
  /// Few matches go long, so the last sets rest on a putt or two.
  static int setsWithEnough(List<int> puttsPerSet) {
    final int short = puttsPerSet.indexWhere((p) => p < pointPutts);
    return short < 0 ? puttsPerSet.length : short;
  }
}
