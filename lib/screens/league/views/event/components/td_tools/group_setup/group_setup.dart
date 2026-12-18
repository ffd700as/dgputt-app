import 'package:dgputt/components/default_dialog.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/group_setup/group_setup_screen.dart';
import 'package:dgputt/models/league_event_enums.dart';

import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_text.dart';

class GroupSetup extends StatelessWidget {
  final int index;
  final LeagueEventProvider value;

  const GroupSetup({super.key, required this.index, required this.value});

  @override
  Widget build(BuildContext context) {
    return AppButton.primary(
      disabled: value.roundFinished(index),
      icon: Icons.group,
      label: 'Groups',
      size: AppButtonSize.compact,
      onPressed: () => open(context, value, index),
    );
  }

  /// Opens group setup for round [index], or explains what is missing
  /// first (teams in a Classic doubles event, or checked-in players).
  static void open(BuildContext context, LeagueEventProvider value, int index) {
    if (value.eventType == EventType.classic &&
        value.isDoubles &&
        !value.allDoublesPaired) {
      _showInfo(
        context,
        title: 'Teams not set',
        message: 'Set up teams before grouping for Classic doubles events.',
      );
      return;
    }
    if (value.checkedInPlayers.isEmpty) {
      _showInfo(
        context,
        title: 'No players checked in',
        message:
            'Groups are made from checked-in players, and nobody has '
            'checked in yet.\n\nAsk players to check in, or check them '
            'in from "Manage Players".',
      );
      return;
    }
    value.initializeGroupNumbers(index);
    _openGroupSetup(context, index);
  }

  static void _showInfo(
    BuildContext context, {
    required String title,
    required String message,
  }) {
    showDefaultDialog(
      context: context,
      title: title,
      content: AppText.body(message, context: context),
      actions: [
        AppButton.ghost(
          label: 'Got it',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }

  static void _openGroupSetup(BuildContext context, int index) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => GroupSetupScreen(index: index)),
    );
  }
}
