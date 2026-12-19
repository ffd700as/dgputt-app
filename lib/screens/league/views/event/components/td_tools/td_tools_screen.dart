import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/components/offline_banner.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/add_player.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/edit_event_form.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/manage_players.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/send_message_to_players.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/td_tools_page_view.dart';
import 'package:dgputt/screens/league/views/event/cornhole/components/td_tools/cornhole_td_tools_page_view.dart';
import 'package:dgputt/screens/league/views/event/views/bracket/bracket_td_tools_page_view.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/finish_event_flow.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

enum _TdMenuAction {
  toggleRegistration,
  addPlayer,
  managePlayers,
  finishEvent,
  editEvent,
  sendMessage,
}

class TdToolsScreen extends StatelessWidget {
  const TdToolsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final value = context.watch<LeagueEventProvider>();

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 54,
        title: AppText.heading1('TD Tools'),
        actions: [
          if (!value.finished)
            PopupMenuButton<_TdMenuAction>(
              icon: Icon(Icons.more_vert, color: context.appColors.textPrimary),
              itemBuilder: (context) => _buildMenuItems(context, value),
              onSelected: (action) => _handleAction(context, action, value),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            const OfflineBanner(),
            value.eventType == EventType.bracket
                ? const BracketTdToolsPageView()
                : value.eventFormat == EventFormat.cornhole
                ? const CornholeTdToolsPageView()
                : const TdToolsPageView(),
          ],
        ),
      ),
    );
  }

  List<PopupMenuEntry<_TdMenuAction>> _buildMenuItems(
    BuildContext context,
    LeagueEventProvider value,
  ) {
    return [
      PopupMenuItem(
        value: _TdMenuAction.toggleRegistration,
        child: _TdMenuRow(
          icon: value.regOpen ? Icons.block : Icons.replay,
          label: value.regOpen ? 'Close Registration' : 'Open Registration',
        ),
      ),
      const PopupMenuItem(
        value: _TdMenuAction.addPlayer,
        child: _TdMenuRow(icon: Icons.person_add, label: 'Add Players'),
      ),
      const PopupMenuItem(
        value: _TdMenuAction.managePlayers,
        child: _TdMenuRow(icon: Icons.list, label: 'Manage Players'),
      ),
      PopupMenuItem(
        value: _TdMenuAction.finishEvent,
        child: _TdMenuRow(
          icon: value.finished ? Icons.lock_open : Icons.lock,
          label: value.finished ? 'Reopen Event' : 'Finish Event',
        ),
      ),
      const PopupMenuItem(
        value: _TdMenuAction.editEvent,
        child: _TdMenuRow(icon: Icons.edit, label: 'Edit Event'),
      ),
      const PopupMenuItem(
        value: _TdMenuAction.sendMessage,
        child: _TdMenuRow(icon: Icons.campaign, label: 'Send Message'),
      ),
    ];
  }

  void _handleAction(
    BuildContext context,
    _TdMenuAction action,
    LeagueEventProvider value,
  ) {
    switch (action) {
      case _TdMenuAction.toggleRegistration:
        if (value.regOpen) {
          value.changeEventRegistrationState(EventRegistrationState.closed);
        } else {
          value.changeEventRegistrationState(EventRegistrationState.open);
        }
        break;
      case _TdMenuAction.addPlayer:
        _showAddPlayer(context);
        break;
      case _TdMenuAction.managePlayers:
        _showViewPlayers(context);
        break;
      case _TdMenuAction.finishEvent:
        finishEventWithProgress(context, value);
        break;
      case _TdMenuAction.editEvent:
        _showEditEvent(context);
        break;
      case _TdMenuAction.sendMessage:
        _showSendMessage(context);
        break;
    }
  }

  void _showAddPlayer(BuildContext context) {
    bottomSheetScrollcontrolled(
      context: context,
      header: 'Add Players',
      height: 0.9,
      content: [const AddPlayer()],
    );
  }

  void _showViewPlayers(BuildContext context) {
    bottomSheetScrollcontrolled(
      context: context,
      header: 'Manage Players',
      height: 0.9,
      content: [const ManagePlayers()],
    );
  }

  void _showEditEvent(BuildContext context) {
    bottomSheetScrollcontrolled(
      context: context,
      header: 'Edit Event',
      height: 0.9,
      content: [const EditEventForm()],
    );
  }

  void _showSendMessage(BuildContext context) {
    bottomSheetScrollcontrolled(
      context: context,
      header: 'Send Message to Players',
      height: 0.6,
      content: [const SendMessageToPlayers()],
    );
  }
}

class _TdMenuRow extends StatelessWidget {
  final IconData icon;
  final String label;

  const _TdMenuRow({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Row(
      children: [
        Icon(icon, color: colors.textPrimary),
        const SizedBox(width: 12),
        AppText.bodySmall(label, context: context),
      ],
    );
  }
}
