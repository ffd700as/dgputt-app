import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/group_setup/group_setup.dart';
import 'package:dgputt/screens/league/views/event/shared/td_tools/td_setup_checklist.dart';
import 'package:dgputt/screens/league/views/event/shared/td_tools/td_setup_steps.dart';
import 'package:dgputt/screens/league/views/event/shared/td_tools/td_setup_summary.dart';
import 'package:material_ui/material_ui.dart';

/// Getting a Classic event's first round ready: check in, make teams
/// (doubles), set up groups (when the TD runs groups), then start.
class TdRoundOneSetup extends StatelessWidget {
  const TdRoundOneSetup({
    super.key,
    required this.value,
    required this.usesTdGroups,
  });

  final LeagueEventProvider value;
  final bool usesTdGroups;

  static const int _roundIndex = 0;

  @override
  Widget build(BuildContext context) {
    final bool doubles = value.isDoubles;
    final int groups = value.groupCountForRound(_roundIndex);

    return TdSetupChecklist(
      below: value.eventFormat == EventFormat.stations
          ? TdSetupSummary(
              items: [TdSetupItem.format(context, value, _roundIndex)],
            )
          : null,
      steps: [
        TdSetupSteps.checkIn(context, value, minimum: doubles ? 2 : 1),
        if (doubles) TdSetupSteps.teams(context, value),
        if (usesTdGroups)
          TdSetupStep(
            title: 'Set up groups',
            done: value.groupsReady(_roundIndex),
            doneText: groups > 0
                ? '$groups ${groups == 1 ? 'group' : 'groups'}'
                : 'Groups are ready',
            currentText: 'Put every checked-in player in a group.',
            waitText: doubles ? 'Needs teams first' : 'Needs players first',
            editLabel: 'Edit',
            onEdit: () => GroupSetup.open(context, value, _roundIndex),
            action: TdSetupAction(
              label: 'Set up groups',
              icon: Icons.group,
              onPressed: () => GroupSetup.open(context, value, _roundIndex),
            ),
          ),
        TdSetupSteps.start(
          value,
          waitText: usesTdGroups
              ? 'Needs groups first'
              : doubles
              ? 'Needs teams first'
              : 'Needs players first',
        ),
      ],
    );
  }
}
