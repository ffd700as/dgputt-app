import 'package:material_ui/material_ui.dart';
import 'package:flutter/widgets.dart';

/// Enumeration of available games for progress tracking.
enum GameType {
  stormputt,
  twenty,
  fifty,
  hundred,
  survival,
  runsjo,
  froysa,
  shuffle,
  aim,
  jyly,
  jylylong,
  cornhole,
  sevens,
  streak,
}

/// Available raw variant codes for each game.
extension GameTypeVariants on GameType {
  /// Returns the list of variant suffix codes for this game.
  List<String> get variants {
    switch (this) {
      case GameType.stormputt:
      case GameType.froysa:
      case GameType.jyly:
      case GameType.jylylong:
      case GameType.cornhole:
      case GameType.sevens:
        return [];
      case GameType.survival:
        return ['2s', '3s', '2r', '4r', '6r'];
      case GameType.runsjo:
      case GameType.shuffle:
        return List<String>.generate(9, (i) => '$i');
      case GameType.aim:
        return [];
      case GameType.twenty:
      case GameType.fifty:
      case GameType.hundred:
      case GameType.streak:
        // Distance-based codes will be generated at runtime based on dst
        return [];
    }
  }
}

/// Extension to provide metadata for GameType values.
extension GameTypeX on GameType {
  /// The string key used in data models.
  String get key => name;

  /// Human-readable label for UI.
  String get label {
    switch (this) {
      case GameType.stormputt:
        return 'StormPutt';
      case GameType.twenty:
        return 'Twenty';
      case GameType.fifty:
        return 'Fifty';
      case GameType.hundred:
        return 'Hundred';
      case GameType.survival:
        return 'Survival';
      case GameType.runsjo:
        return 'Runsjø';
      case GameType.froysa:
        return 'Frøysa';
      case GameType.shuffle:
        return 'Shuffle';
      case GameType.aim:
        return 'Aim';
      case GameType.jyly:
        return 'Jyly';
      case GameType.jylylong:
        return 'Jyly long';
      case GameType.cornhole:
        return 'Cornhole';
      case GameType.sevens:
        return 'Sevens';
      case GameType.streak:
        return 'Streak';
    }
  }
}

class Game {
  String title, subtitle, dbString, short, putters;
  List<String> description;
  IconData icon;
  int time;
  Widget game;
  bool free;

  Game({
    required this.title,
    required this.subtitle,
    required this.dbString,
    required this.short,
    required this.description,
    required this.putters,
    required this.icon,
    required this.time,
    required this.game,
    required this.free,
  });
}

GameType? gameTypeFromKey(String raw) {
  final key = raw.toLowerCase();

  if (key.contains('stormputt')) {
    return GameType.stormputt;
  } else if (key.contains('twenty')) {
    return GameType.twenty;
  } else if (key.contains('fifty')) {
    return GameType.fifty;
  } else if (key.contains('hundred')) {
    return GameType.hundred;
  } else if (key.contains('survival')) {
    return GameType.survival;
  } else if (key.contains('runsjo')) {
    return GameType.runsjo;
  } else if (key.contains('froysa')) {
    return GameType.froysa;
  } else if (key.contains('shuffle')) {
    return GameType.shuffle;
  } else if (key.contains('aim')) {
    return GameType.aim;
  } else if (key.contains('jylylong')) {
    return GameType.jylylong;
  } else if (key.contains('jyly')) {
    return GameType.jyly;
  } else if (key.contains('cornhole') || key.contains('charlotte')) {
    return GameType.cornhole;
  } else if (key.contains('sevens')) {
    return GameType.sevens;
  } else if (key.contains('streak')) {
    return GameType.streak;
  }

  return null;
}
