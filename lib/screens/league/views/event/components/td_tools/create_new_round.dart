import 'package:dgputt/components/loading_dialog.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class CreateNewRound extends StatelessWidget {
  final LeagueEventProvider value;
  final int index;
  final PageController pageController;

  const CreateNewRound({
    super.key,
    required this.value,
    required this.index,
    required this.pageController,
  });

  @override
  Widget build(BuildContext context) {
    bool finished = value.roundFinished(index);
    return AppButton.primary(
      disabled:
          value.rounds > index + 1 ||
          ((!finished || value.currentRound < value.rounds) &&
              value.eventType != EventType.flex),
      icon: Icons.add,
      label: 'Create Round ${index + 2}',
      onPressed: () async {
        // This button can sit in a card that goes away once the new round
        // exists, so keep the navigator rather than this context.
        final NavigatorState navigator = Navigator.of(context);
        showLoadingDialog(
          context: context,
          title: 'Creating Round ${index + 2}',
          spinnerColor: context.appColors.success,
        );

        await value.addRoundToEvent();

        if (!navigator.mounted) return;
        navigator.pop();

        if (!pageController.hasClients) return;
        pageController.animateToPage(
          index + 1,
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeInOut,
        );
      },
    );
  }
}
