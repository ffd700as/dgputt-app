import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class EditLeagueAdminUserListTile extends StatelessWidget {
  final Map user;

  const EditLeagueAdminUserListTile({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    // Use context.watch to listen for changes
    final leagueProvider = context.watch<ActiveLeagueProvider>();
    final isAdmin =
        leagueProvider.activeLeague?.admins?.contains(user['id']) ?? false;

    return Card(
      child: ListTile(
        title: AppText.bodySmall(
          user['displayName'],
          fontWeight: FontWeight.bold,
        ),
        trailing: isAdmin
            ? TextButton.icon(
                onPressed: () {
                  // Optionally, implement admin removal functionality
                },
                label: Text(
                  'Added',
                  style: context.appText.bodySmall
                      .copyWith(fontWeight: FontWeight.bold)
                      .copyWith(
                        color: context.appColors.textPrimary.withValues(
                          alpha: 0.8,
                        ),
                      ),
                ),
                icon: Icon(Icons.check, color: context.appColors.success),
              )
            : AppButton.text(
                icon: Icons.add,
                label: 'Add as admin',
                onPressed: () async {
                  await leagueProvider.addAdmin(user['id']);
                },
              ),
      ),
    );
  }
}
