import 'package:dgputt/components/default_dialog.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:material_ui/material_ui.dart';

import '../../views/register_score/register_score_view.dart';

import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class EditScores extends StatelessWidget {
  final LeagueEventProvider value;
  final int index;
  const EditScores({super.key, required this.value, required this.index});

  @override
  Widget build(BuildContext context) {
    void openRegisterScore(bool fromDialog) {
      if (fromDialog) {
        Navigator.of(context).pop();
      }
      value.openAdminRegisterScoreView(index);
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const RegisterScoreView()),
      );
    }

    return AppButton.ghost(
      disabled: value.checkedInPlayers.isEmpty,
      label: 'Edit scores',
      icon: Icons.edit,
      size: AppButtonSize.compact,
      onPressed: () {
        if (value.roundFinished(index)) {
          showDefaultDialog(
            context: context,
            title: 'Scores Saved',
            content: Text(
              'All scores for Round ${index + 1} have been saved.\n\n'
              'Please note that doing changes to the scores now will have effect on the scores in the league, but not on the round that is saved on the players profile.',
            ),
            actions: [
              TextButton(
                style: TextButton.styleFrom(
                  backgroundColor: context.appColors.secondary,
                ),
                onPressed: () => openRegisterScore(true),
                child: AppText.bodySmall(
                  'Got it!',
                  fontWeight: FontWeight.bold,
                  color: context.appColors.onSecondary,
                ),
              ),
            ],
          );
          return;
        } else {
          openRegisterScore(false);
        }
      },
    );
  }
}
