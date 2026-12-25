import 'package:dgputt/models/custom_game.dart';
import 'package:dgputt/models/practice_home.dart';
import 'package:dgputt/providers/practice_home_provider.dart';
import 'package:dgputt/screens/custom_game/edit_game_screen.dart';
import 'package:dgputt/screens/custom_game/play_game_screen.dart';
import 'package:dgputt/utils/show_subscribe_bodysheet.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Opens [game], or the subscription offer when it is locked.
Future<void> openPracticeGame(BuildContext context, PracticeGame game) async {
  if (game.locked) {
    showSubscribebodySheet(context);
    return;
  }
  // Lets the tap be seen before the page changes.
  await Future<void>.delayed(const Duration(milliseconds: 200));
  if (!context.mounted) return;
  final own = game.own;
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => own == null ? game.tile.game : PlayGameScreen(game: own),
    ),
  );
  FirebaseAnalytics.instance.logScreenView(
    screenClass: 'Game',
    // Never an own game's name: players write those themselves.
    screenName: own == null ? game.tile.title : 'Custom game',
  );
}

/// Lets the player change or delete a game they made.
Future<void> editPracticeGame(
  BuildContext context,
  CustomGame game, {
  required bool locked,
}) async {
  if (locked) {
    showSubscribebodySheet(context);
    return;
  }
  await Navigator.of(context).push<EditGameResult>(
    MaterialPageRoute(builder: (_) => EditGameScreen(game: game)),
  );
}

/// Lets the player make a game, and puts it on the practice page.
Future<void> createPracticeGame(
  BuildContext context, {
  required bool locked,
}) async {
  if (locked) {
    showSubscribebodySheet(context);
    return;
  }
  final home = context.read<PracticeHomeProvider>();
  FirebaseAnalytics.instance.logScreenView(
    screenClass: 'Game',
    screenName: 'Create game',
  );
  final result = await Navigator.of(context).push<EditGameResult>(
    MaterialPageRoute(builder: (_) => const EditGameScreen()),
  );
  final game = result?.game;
  if (game != null) home.addNewGame(PracticeGame.ownId(game));
}
