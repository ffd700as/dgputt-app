import 'package:material_ui/material_ui.dart';

/// The icons a player can choose between for their own game.
///
/// Games and played rounds are stored with [name], so a name can never change
/// or be removed.
enum CustomGameIcon {
  golf(Icons.sports_golf),
  target(Icons.gps_fixed),
  ladder(Icons.stairs),
  trophy(Icons.emoji_events),
  bolt(Icons.bolt),
  fire(Icons.whatshot),
  star(Icons.star),
  heart(Icons.favorite),
  timer(Icons.timer),
  flag(Icons.flag),
  mountain(Icons.terrain),
  tree(Icons.park),
  home(Icons.home),
  sun(Icons.wb_sunny),
  snow(Icons.ac_unit),
  rocket(Icons.rocket_launch),
  dice(Icons.casino),
  brain(Icons.psychology);

  const CustomGameIcon(this.data);

  final IconData data;

  /// The icon stored as [name], or [golf] when there is none this version
  /// knows.
  static CustomGameIcon fromName(Object? name) =>
      values.asNameMap()['$name'] ?? golf;
}
