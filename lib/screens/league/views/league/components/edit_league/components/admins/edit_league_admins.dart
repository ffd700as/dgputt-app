import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/providers/league/active_league/active_league_provider.dart';
import 'package:dgputt/services/data/convert_services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'edit_league_add_admin_sheet.dart';

import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class EditLeagueAdmins extends StatefulWidget {
  final List<dynamic> admins;
  const EditLeagueAdmins({super.key, required this.admins});

  @override
  State<EditLeagueAdmins> createState() => _EditLeagueAdminsState();
}

class _EditLeagueAdminsState extends State<EditLeagueAdmins> {
  @override
  Widget build(BuildContext context) {
    // Outlined like the other fields in the edit league form rather than a
    // raised card, so it lines up with them.
    return Material(
      color: context.appColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(
          color: context.appColors.textPrimary.withValues(alpha: 0.2),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: 16),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        title: AppText.body('Admins', fontWeight: FontWeight.bold),
        subtitle: AppText.bodySmall(
          'Changes to admins are saved right away.',
          color: context.appColors.textMuted,
        ),
        trailing: Text(
          widget.admins.length.toString(),
          style: context.appText.body
              .copyWith(fontWeight: FontWeight.bold)
              .copyWith(color: context.appColors.secondary),
        ),
        children: [
          // Add admin
          AppButton.text(
            onPressed: () => showAddAdminSheet(context),
            label: 'Add admins',
            icon: Icons.add,
          ),

          const VerticalGap.small(),
          ListView.builder(
            physics: const NeverScrollableScrollPhysics(),
            itemCount: widget.admins.length,
            shrinkWrap: true,
            itemBuilder: (context, index) {
              final adminUid = widget.admins[index];
              return FutureBuilder(
                future: ConvertServices().getDisplayNameFromUid(adminUid),
                builder: (ctx, snapshot) {
                  if (!snapshot.hasData) {
                    return const CircularProgressIndicator.adaptive();
                  }
                  final adminName = snapshot.data.toString();
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 4.0),
                    child: ListTile(
                      tileColor: index.isEven
                          ? context.appColors.secondary.withValues(alpha: 0.1)
                          : context.appColors.background,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      title: AppText.bodySmall(adminName),
                      trailing: AppButton.text(
                        label: 'Remove',
                        icon: Icons.remove,
                        onPressed: () {
                          if (widget.admins.length == 1) {
                            showErrorSnackbar(
                              'Can\'t remove last admin',
                              'The league needs at least one admin!',
                              context,
                            );
                          } else {
                            setState(() {
                              context.read<ActiveLeagueProvider>().removeAdmin(
                                adminUid,
                              );
                            });
                          }
                        },
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }

  void showAddAdminSheet(BuildContext context) {
    bottomSheetScrollcontrolled(
      header: 'Add Admin',
      height: 0.85,
      context: context,
      content: [const AddAdminSheet()],
    );
  }
}
