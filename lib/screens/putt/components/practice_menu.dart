import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/screens/admin/admin.dart';
import 'package:dgputt/screens/profile/views/settings.dart';
import 'package:dgputt/screens/putt/components/about_dgputt.dart';
import 'package:dgputt/screens/putt/edit_practice_screen.dart';
import 'package:dgputt/screens/putt_check/putt_check_screen.dart';
import 'package:material_ui/material_ui.dart';

enum _MenuAction { editPractice, settings, about, puttCheck, admin }

/// The menu of the practice page.
class PracticeMenuButton extends StatelessWidget {
  const PracticeMenuButton({
    super.key,
    required this.showAdmin,
    required this.fullAccess,
  });

  final bool showAdmin;
  final bool fullAccess;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final entries = <PopupMenuEntry<_MenuAction>>[
      const PopupMenuItem(
        value: _MenuAction.editPractice,
        child: _MenuRow(icon: Icons.edit, label: 'Edit screen'),
      ),
      const PopupMenuItem(
        value: _MenuAction.settings,
        child: _MenuRow(icon: Icons.settings, label: 'Settings'),
      ),
      const PopupMenuItem(
        value: _MenuAction.about,
        child: _MenuRow(icon: Icons.info_outline, label: 'About dgputt'),
      ),
    ];
    if (showAdmin) {
      // Only for us until TechDisc has agreed to commercial use of its API.
      entries.add(
        const PopupMenuItem(
          value: _MenuAction.puttCheck,
          child: _MenuRow(icon: Icons.sensors, label: 'Putt check'),
        ),
      );
      entries.add(
        const PopupMenuItem(
          value: _MenuAction.admin,
          child: _MenuRow(icon: Icons.admin_panel_settings, label: 'Admin'),
        ),
      );
    }

    return PopupMenuButton<_MenuAction>(
      icon: Icon(Icons.menu, color: colors.textPrimary),
      itemBuilder: (context) => entries,
      onSelected: (action) {
        switch (action) {
          case _MenuAction.editPractice:
            Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => EditPracticeScreen(fullAccess: fullAccess),
              ),
            );
            break;
          case _MenuAction.settings:
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const Settings()),
            );
            break;
          case _MenuAction.about:
            AboutDgputt.show(context);
            break;
          case _MenuAction.puttCheck:
            Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const PuttCheckScreen()),
            );
            break;
          case _MenuAction.admin:
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const Admin()),
            );
            break;
        }
      },
    );
  }
}

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final String label;
  const _MenuRow({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Row(
      children: [
        Icon(icon, color: colors.textPrimary),
        const HorizontalGap.small(),
        AppText.bodySmall(label, context: context),
      ],
    );
  }
}
