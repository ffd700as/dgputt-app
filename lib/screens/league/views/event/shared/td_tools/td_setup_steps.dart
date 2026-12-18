import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/manage_players.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/teams_setup/teams_setup.dart';
import 'package:dgputt/screens/league/views/event/shared/td_tools/td_setup_checklist.dart';
import 'package:material_ui/material_ui.dart';

/// The setup steps every event format shares, so Classic, Cornhole and
/// Bracket word and gate them the same way.
class TdSetupSteps {
  const TdSetupSteps._();

  static void _openPlayers(BuildContext context) => bottomSheetScrollcontrolled(
    context: context,
    header: 'Manage Players',
    height: 0.9,
    content: [const ManagePlayers()],
  );

  /// Done once [minimum] players have checked in.
  static TdSetupStep checkIn(
    BuildContext context,
    LeagueEventProvider value, {
    required int minimum,
  }) {
    final int checkedIn = value.checkedInPlayers.length;
    return TdSetupStep(
      title: 'Check in players',
      done: checkedIn >= minimum,
      doneText: '$checkedIn of ${value.players.length} checked in',
      currentText: minimum == 1
          ? 'At least 1 player needs to check in.'
          : 'At least $minimum players need to check in '
                '($checkedIn so far).',
      waitText: '',
      editLabel: 'Manage',
      onEdit: () => _openPlayers(context),
      action: TdSetupAction(
        label: 'Manage players',
        icon: Icons.how_to_reg,
        onPressed: () => _openPlayers(context),
      ),
    );
  }

  /// Fixed doubles teams: done once every checked-in player has a partner.
  static TdSetupStep teams(BuildContext context, LeagueEventProvider value) {
    final int teams = value.checkedInTeams.length;
    final int unpaired = value.checkedInPlayers
        .where((p) => value.pairIdForUid(p.uid) == null)
        .length;
    return TdSetupStep(
      title: 'Make teams',
      done: value.allDoublesPaired,
      doneText: '$teams ${teams == 1 ? 'team' : 'teams'}',
      currentText: unpaired == 0
          ? 'Pair every checked-in player. Teams stay the same all event.'
          : '$unpaired checked-in '
                '${unpaired == 1 ? 'player is' : 'players are'} not in a '
                'team yet. Teams stay the same all event.',
      waitText: 'Needs players checked in first',
      editLabel: 'Edit',
      onEdit: () => TeamsSetup.open(context, value),
      action: TdSetupAction(
        label: 'Make teams',
        icon: Icons.groups,
        onPressed: () => TeamsSetup.open(context, value),
      ),
    );
  }

  /// The last step: starting round 1 for everyone.
  static TdSetupStep start(
    LeagueEventProvider value, {
    required String waitText,
  }) {
    return TdSetupStep(
      title: 'Start round 1',
      done: false,
      currentText: 'Players can score once you start.',
      waitText: waitText,
      action: TdSetupAction(
        label: 'Start round 1',
        icon: Icons.play_arrow,
        onPressed: () => value.changeCurrentRoundState(1),
      ),
    );
  }
}
