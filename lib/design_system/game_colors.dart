import 'package:material_ui/material_ui.dart';

import '../models/game.dart';
import 'app_colors_theme.dart';

class GameColors {
  const GameColors(this._colors);

  final AppColorsTheme _colors;

  Color get stormputt => _colors.gameStormputt;
  Color get twenty => _colors.gameTwenty;
  Color get fifty => _colors.gameFifty;
  Color get hundred => _colors.gameHundred;
  Color get jyly => _colors.gameJyly;
  Color get jylyLong => _colors.gameJylyLong;
  Color get runsjo => _colors.gameRunsjo;
  Color get shuffle => _colors.gameShuffle;
  Color get aim => _colors.gameAim;
  Color get survival => _colors.gameSurvival;
  Color get froysa => _colors.gameFroysa;
  Color get cornhole => _colors.gameCornhole;
  Color get sevens => _colors.gameSevens;
  Color get streak => _colors.gameStreak;
  Color get puttingLab => _colors.gamePuttingLab;

  Color colorFor(GameType type) {
    switch (type) {
      case GameType.stormputt:
        return stormputt;
      case GameType.twenty:
        return twenty;
      case GameType.fifty:
        return fifty;
      case GameType.hundred:
        return hundred;
      case GameType.survival:
        return survival;
      case GameType.runsjo:
        return runsjo;
      case GameType.froysa:
        return froysa;
      case GameType.shuffle:
        return shuffle;
      case GameType.aim:
        return aim;
      case GameType.jyly:
        return jyly;
      case GameType.jylylong:
        return jylyLong;
      case GameType.cornhole:
        return cornhole;
      case GameType.sevens:
        return sevens;
      case GameType.streak:
        return streak;
    }
  }

  Color colorForKey(String key) {
    final type = gameTypeFromKey(key);
    if (type != null) {
      return colorFor(type);
    }
    // On the Practice home like a drill, but not a game with statistics, so it
    // has no GameType.
    if (key == 'puttinglab') return puttingLab;
    return _colors.ctaPrimary;
  }

  Color get cornholeAccent => _colors.gameCornholeAccent;
  Color get roundHighlight => _colors.roundHighlight;
}

extension GameColorsBuildContext on BuildContext {
  GameColors get gameColors {
    final colors = Theme.of(this).extension<AppColorsTheme>();
    assert(
      colors != null,
      'AppColorsTheme must be added to the theme before using gameColors.',
    );
    return GameColors(colors!);
  }
}
