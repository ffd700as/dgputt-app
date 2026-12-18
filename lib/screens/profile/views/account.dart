import 'dart:io';

import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/screens/paywall/info_tile.dart';
import 'package:dgputt/services/auth/auth_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/app_button.dart';

class Account extends StatelessWidget {
  const Account({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: AppText.heading2('Account')),
      body: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.7,
            child: SingleChildScrollView(
              child: Column(
                children: [
                  const DeleteAccount(),
                  Platform.isIOS
                      ? const Card(child: InfoTile(moreView: true))
                      : Container(),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 32),
            child: AppButton.ghost(
              label: 'Sign out',
              icon: Icons.logout,
              onPressed: () {
                context.read<AuthService>().signOut();
              },
            ),
          ),
        ],
      ),
    );
  }
}

class DeleteAccount extends StatelessWidget {
  const DeleteAccount({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ExpansionTile(
        title: AppText.body('Delete my account and data', context: context),
        subtitle: AppText.body('Tap to read more', context: context),
        leading: Container(
          height: 30,
          width: 30,
          decoration: BoxDecoration(
            color: context.appColors.error,
            borderRadius: BorderRadius.circular(5),
          ),
          child: Icon(
            Icons.delete_forever,
            color: context.appColors.onError,
            size: 20,
          ),
        ),
        children: [
          AppText.body(
            'You can, at any time, choose to delete your dgputt account.\nAfter your account is deleted, you will not be able to sign in to dgputt and your data will be gone.\n\nIf you have an active subscription, be sure to terminate that in the App Store or Google Play.',
          ),
          const VerticalGap.small(),
          AppButton.destructive(
            icon: Icons.delete_forever,
            label: 'Request to delete my acccount',
            onPressed: () {
              showDialog(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Confirm Deletion'),
                  content: const Text(
                    'Are you sure you want to send a request to delete your dgputt account and data?\nThis can not be undone.',
                  ),
                  actions: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AppButton.destructive(
                          onPressed: () async {
                            context.read<AuthService>().deleteUser(context);
                            Navigator.of(ctx).pop();
                          },
                          label: 'Confirm',
                        ),
                        const VerticalGap.small(),
                        AppButton.ghost(
                          onPressed: () {
                            Navigator.of(ctx).pop();
                          },
                          label: 'Cancel',
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
