import 'package:dgputt/components/default_dialog.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class SaveRounds extends StatelessWidget {
  final LeagueEventProvider value;
  final int index;
  const SaveRounds({super.key, required this.value, required this.index});

  @override
  Widget build(BuildContext context) {
    bool isCurrentRound = value.currentRound == index + 1;
    List<LeaguePlayer> playerList = value.checkedInPlayers.toList();
    return AppButton.primary(
      icon: Icons.save,
      disabled: value.eventType == EventType.flex
          ? value.roundFinished(index)
          : value.areCurrentRoundFinished || !isCurrentRound,
      label: 'Save Scores for Round ${index + 1}',
      onPressed: () {
        showDefaultDialog(
          context: context,
          title: 'Confirm',
          content: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Are you sure you are ready to save all scores?\nThis can\'t be undone.',
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                'Cancel',
                style: context.appText.body
                    .copyWith(fontWeight: FontWeight.bold)
                    .copyWith(color: context.appColors.error),
              ),
            ),
            TextButton(
              onPressed: () async {
                // Saving the last scores finishes the round, and the TD tools
                // then swap this button for the "Round saved" card. Its
                // context is gone by the time the save returns, so hold on to
                // the navigator to close the progress dialog.
                final NavigatorState navigator = Navigator.of(context);
                navigator.pop();
                showDialog(
                  context: context,
                  barrierDismissible: false,
                  builder: (BuildContext context) {
                    return Dialog(
                      child: Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: Consumer<LeagueEventProvider>(
                          builder: (context, value, _) {
                            return Column(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                CupertinoActivityIndicator(
                                  color: context.appColors.success,
                                  radius: 36,
                                ),
                                const VerticalGap.small(),
                                AppText.body(
                                  'Saving Round ${value.currentRound}',
                                  textAlign: TextAlign.center,
                                  fontWeight: FontWeight.bold,
                                ),
                                AppText.bodySmall(
                                  'Keep this window open until complete.',
                                  textAlign: TextAlign.center,
                                ),
                                TweenAnimationBuilder(
                                  tween: Tween<double>(
                                    begin: 0,
                                    end: value.saveProgress,
                                  ),
                                  duration: const Duration(milliseconds: 400),
                                  builder:
                                      (
                                        BuildContext context,
                                        double progressValue,
                                        Widget? child,
                                      ) {
                                        return AppText.heading2(
                                          '${progressValue.toInt()}%',
                                        );
                                      },
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    );
                  },
                );

                try {
                  await value.finishAndSaveRoundsForPlayers(
                    playerList,
                    context,
                    index,
                  );
                } finally {
                  if (navigator.mounted) navigator.pop();
                }
              },
              style: TextButton.styleFrom(
                backgroundColor: context.appColors.success,
              ),
              child: AppText.body(
                'Save Scores',
                fontWeight: FontWeight.bold,
                color: context.appColors.onSecondary,
              ),
            ),
          ],
        );
      },
    );
  }
}
