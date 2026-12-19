import 'package:dgputt/components/success_snackbar.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/group_setup/group_setup_body.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/group_setup/group_setup_confirm.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Full-screen group setup for one round. A page rather than a bottom sheet:
/// admins stay here a while dragging players around, and a sheet's own
/// swipe-to-close competes with those drags.
class GroupSetupScreen extends StatelessWidget {
  final int index;

  const GroupSetupScreen({super.key, required this.index});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 54,
        title: AppText.heading1('Round ${index + 1} groups'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'More',
            icon: Icon(Icons.more_horiz, color: context.appColors.textPrimary),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'reset',
                child: Row(
                  children: [
                    const Icon(Icons.refresh),
                    const HorizontalGap.small(),
                    AppText.body('Reset groups'),
                  ],
                ),
              ),
            ],
            onSelected: (_) => _resetGroups(context),
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: context.appDimensions.paddingPage,
          children: [GroupSetupBody(index: index)],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: context.appDimensions.paddingPage,
          child: AppButton.secondary(
            label: 'Done',
            width: double.infinity,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
      ),
    );
  }

  Future<void> _resetGroups(BuildContext context) async {
    final bool confirmed = await confirmGroupAction(
      context,
      title: 'Reset groups?',
      message:
          'Every player in round ${index + 1} goes back to unassigned. '
          'This cannot be undone.',
      confirmLabel: 'Reset',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    await context.read<LeagueEventProvider>().resetGroups(index);
    if (context.mounted) {
      showSuccessSnackbar(
        'Groups reset',
        'Everyone in round ${index + 1} is unassigned.',
        context,
      );
    }
  }
}
