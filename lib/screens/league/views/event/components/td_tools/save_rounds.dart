import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/save_round_message.dart';
import 'package:dgputt/services/league/round_save_result.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class SaveRounds extends StatelessWidget {
  final LeagueEventProvider value;
  final int index;
  const SaveRounds({super.key, required this.value, required this.index})
    : missingStatistics = false;

  /// Only adds saved rounds that are missing from the players' statistics.
  const SaveRounds.missingStatistics({
    super.key,
    required this.value,
    required this.index,
  }) : missingStatistics = true;

  final bool missingStatistics;

  @override
  Widget build(BuildContext context) {
    if (missingStatistics) {
      return AppButton.primary(
        icon: Icons.save,
        label: 'Save missing statistics',
        onPressed: () => _saveUntilDone(Navigator.of(context), <String>{}),
      );
    }
    final bool isCurrentRound = value.currentRound == index + 1;
    return AppButton.primary(
      icon: Icons.save,
      disabled: value.eventType == EventType.flex
          ? value.roundFinished(index)
          : value.areCurrentRoundFinished || !isCurrentRound,
      label: 'Save Scores for Round ${index + 1}',
      // Saving the last scores finishes the round, and the TD tools then swap
      // this button for the "Round saved" card. Its context is gone by the
      // time the save returns, so everything runs on the navigator instead.
      onPressed: () => _confirmAndSave(Navigator.of(context)),
    );
  }

  /// Asks, saves, and asks again for as long as players without scores turn
  /// up that the TD has not seen and agreed to.
  Future<void> _confirmAndSave(NavigatorState navigator) async {
    while (navigator.mounted) {
      final Set<String>? agreedDns = await _confirm(navigator.context);
      if (agreedDns == null || !navigator.mounted) return;

      final RoundSaveResult result = await _saveUntilDone(navigator, agreedDns);
      if (!navigator.mounted || result.notSaved.isNotEmpty) return;
      if (result.withoutScores.isEmpty) return;
    }
  }

  /// The uids of the players the TD agreed to mark as DNS, or null when the
  /// TD cancelled. The dialog follows the event while it is open.
  Future<Set<String>?> _confirm(BuildContext context) {
    return showDialog<Set<String>>(
      context: context,
      builder: (BuildContext dialogContext) => Consumer<LeagueEventProvider>(
        builder: (BuildContext context, LeagueEventProvider event, _) {
          final List<LeaguePlayer> missing = playersWithoutScores(
            event.checkedInPlayers,
            index,
          );
          return AlertDialog(
            title: AppText.heading2('Save round ${index + 1}?'),
            content: SingleChildScrollView(
              child: SaveRoundMessage(
                namesWithoutScores: [
                  for (final LeaguePlayer p in missing)
                    p.displayName ?? 'Unknown player',
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: AppText.body(
                  'Cancel',
                  fontWeight: FontWeight.bold,
                  color: context.appColors.error,
                ),
              ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(<String>{
                  for (final LeaguePlayer p in missing)
                    if (p.uid != null) p.uid!,
                }),
                style: TextButton.styleFrom(
                  backgroundColor: missing.isEmpty
                      ? context.appColors.success
                      : context.appColors.error,
                ),
                child: AppText.body(
                  missing.isEmpty ? 'Save Scores' : 'Save with DNS',
                  fontWeight: FontWeight.bold,
                  color: missing.isEmpty
                      ? context.appColors.onSecondary
                      : context.appColors.onError,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Saves, and offers to try again for as long as something is missing. Asked
  /// here because with only statistics missing the round counts as saved, and
  /// the button that started this is gone.
  Future<RoundSaveResult> _saveUntilDone(
    NavigatorState navigator,
    Set<String> agreedDns,
  ) async {
    RoundSaveResult result = await _save(navigator, agreedDns);
    while (result.notSaved.isNotEmpty &&
        navigator.mounted &&
        await _tryAgain(navigator, result.notSaved) &&
        navigator.mounted) {
      result = await _save(navigator, agreedDns);
    }
    return result;
  }

  Future<bool> _tryAgain(
    NavigatorState navigator,
    List<String> notSaved,
  ) async {
    final bool? again = await showDialog<bool>(
      context: navigator.context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: AppText.heading2('Not all scores were saved'),
        content: SingleChildScrollView(
          child: AppText.body(
            'Check your connection and try again. '
            'Missing: ${notSaved.join(', ')}',
          ),
        ),
        actions: [
          AppButton.text(
            label: 'Cancel',
            onPressed: () => Navigator.of(dialogContext).pop(false),
          ),
          AppButton.primary(
            label: 'Try again',
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
      ),
    );
    return again ?? false;
  }

  Future<RoundSaveResult> _save(
    NavigatorState navigator,
    Set<String> agreedDns,
  ) async {
    showDialog<void>(
      context: navigator.context,
      barrierDismissible: false,
      builder: (_) => _SavingDialog(index: index),
    );
    try {
      return await value.finishAndSaveRoundsForPlayers(
        missingStatistics
            ? playersMissingStatistics(value.checkedInPlayers, index)
            : List<LeaguePlayer>.of(value.checkedInPlayers),
        navigator.context,
        index,
        agreedDns: agreedDns,
      );
    } finally {
      if (navigator.mounted) navigator.pop();
    }
  }
}

class _SavingDialog extends StatelessWidget {
  const _SavingDialog({required this.index});

  final int index;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Dialog(
        child: Padding(
          padding: context.appDimensions.paddingCard,
          child: Consumer<LeagueEventProvider>(
            builder: (context, value, _) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CupertinoActivityIndicator(
                  color: context.appColors.success,
                  radius: 36,
                ),
                const VerticalGap.small(),
                AppText.body(
                  'Saving Round ${index + 1}',
                  textAlign: TextAlign.center,
                  fontWeight: FontWeight.bold,
                ),
                AppText.bodySmall(
                  'Keep this window open until complete.',
                  textAlign: TextAlign.center,
                ),
                TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: value.saveProgress),
                  duration: const Duration(milliseconds: 400),
                  builder: (_, double progress, _) =>
                      AppText.heading2('${progress.toInt()}%'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
