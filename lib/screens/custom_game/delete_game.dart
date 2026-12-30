import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/models/custom_game.dart';
import 'package:dgputt/models/practice_home.dart';
import 'package:dgputt/providers/custom_games_provider.dart';
import 'package:dgputt/providers/practice_home_provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Asks before deleting [game]. Returns whether it was deleted; if that
/// fails, the player is told. [onConfirmed] is called when deleting starts.
Future<bool> deleteCustomGame(
  BuildContext context,
  CustomGame game, {
  VoidCallback? onConfirmed,
}) async {
  final games = context.read<CustomGamesProvider>();
  final home = context.read<PracticeHomeProvider>();
  final ok = await confirmDialog(
    context,
    title: 'Delete ${game.name}?',
    message: 'Rounds you have played stay in your statistics.',
    action: 'Delete',
  );
  if (!ok) return false;
  onConfirmed?.call();
  try {
    await games.delete(FirebaseAuth.instance.currentUser!.uid, game);
  } catch (error) {
    debugPrint('Custom game not deleted: $error');
    if (context.mounted) {
      // Not a snackbar: that would be hidden behind the list of games.
      await showDialog<void>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: AppText.heading2('Not deleted'),
          content: AppText.body('Check your connection and try again.'),
          actions: [
            AppButton.text(
              label: 'OK',
              onPressed: () => Navigator.of(dialog).pop(),
            ),
          ],
        ),
      );
    }
    return false;
  }
  home.removeGame(PracticeGame.ownId(game));
  return true;
}

/// Asks the player to confirm something that can't be undone.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: AppText.heading2(title),
        content: AppText.body(message),
        actions: [
          AppButton.text(
            label: 'Cancel',
            onPressed: () => Navigator.of(dialog).pop(false),
          ),
          AppButton.destructive(
            label: action,
            onPressed: () => Navigator.of(dialog).pop(true),
          ),
        ],
      ),
    ) ??
    false;
