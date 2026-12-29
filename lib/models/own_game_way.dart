import 'package:dgputt/models/format_config.dart';
import 'package:material_ui/material_ui.dart';

/// The ways a player can choose between for their own game. A game stores its
/// win condition and settings, not the way, so the names can change.
enum OwnGameWay {
  score('Score', 'Make as many putts as you can', Icons.scoreboard),
  clock('Beat the clock', 'Most points before time runs out', Icons.timer),
  target(
    'Target',
    'Reach a score in as few stations as you can',
    Icons.gps_fixed,
  ),
  survival('Survival', 'Every miss costs a life', Icons.monitor_heart),
  time('Time', 'Finish as fast as you can', Icons.directions_run),
  gauntlet('Gauntlet', 'Clear each station to move on', Icons.flag),
  makes(
    'Follow your makes',
    'Your makes decide the next station',
    Icons.alt_route,
  );

  const OwnGameWay(this.label, this.description, this.icon);

  final String label;
  final String description;
  final IconData icon;

  static OwnGameWay of(FormatConfig config) => switch (config.roundEnd) {
    RoundEnd.allStations when config.stationOrder == StationOrder.byMakes =>
      makes,
    RoundEnd.allStations when config.timeLimitSeconds > 0 => clock,
    RoundEnd.allStations => score,
    RoundEnd.targetScore => target,
    RoundEnd.survival => survival,
    RoundEnd.time => time,
    RoundEnd.gauntlet => gauntlet,
  };

  RoundEnd get roundEnd => switch (this) {
    score || clock || makes => RoundEnd.allStations,
    target => RoundEnd.targetScore,
    survival => RoundEnd.survival,
    time => RoundEnd.time,
    gauntlet => RoundEnd.gauntlet,
  };

  /// Whether the points of a station count. Elsewhere it is only the hits.
  bool get usesPoints => switch (this) {
    score || clock || target || makes => true,
    survival || time || gauntlet => false,
  };

  /// Whether the stations repeat until the game is over, up to a number of
  /// laps.
  bool get hasMaxLaps => this == target || this == survival;
}
