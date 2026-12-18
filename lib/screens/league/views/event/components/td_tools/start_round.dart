import 'package:dgputt/components/default_dialog.dart';
import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:material_ui/material_ui.dart';

class StartRound extends StatelessWidget {
  final LeagueEventProvider value;
  final int index;
  final bool isFlexEvent;
  const StartRound({
    super.key,
    required this.value,
    required this.index,
    required this.isFlexEvent,
  });

  @override
  Widget build(BuildContext context) {
    bool groupsReady = value.groupsReady(index);
    bool ongoing = value.roundOngoing(index + 1);
    bool finished = value.roundFinished(index);

    if (finished) return Container();
    // Starting is the round's main action; once the event has started,
    // Pause and Resume step back to an outlined button.
    final button = ongoing || value.started
        ? AppButton.outlined
        : AppButton.primary;
    return button(
      icon: !ongoing ? Icons.play_arrow : Icons.pause,
      label: ongoing ? "Pause" : (value.started ? "Resume" : "Start"),
      size: AppButtonSize.compact,
      onPressed: () {
        if (ongoing) {
          showDefaultDialog(
            context: context,
            title: 'Pause round?',
            content: const Text('This will pause the event for all players.'),
            actions: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppButton.text(
                    label: 'Cancel',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  AppButton.primary(
                    label: 'Pause',
                    onPressed: () {
                      Navigator.of(context).pop();
                      value.changeCurrentRoundState(0);
                    },
                  ),
                ],
              ),
            ],
          );
        } else if (value.allowsGrouping && !groupsReady && !isFlexEvent) {
          showErrorSnackbar(
            'Finish Group Setup',
            'Please setup groups before starting Round ${index + 1}',
            context,
          );
        } else {
          value.changeCurrentRoundState(index + 1);
        }
      },
    );
  }
}
