import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:material_ui/material_ui.dart';

/// Asks the admin to confirm a group change that overwrites existing groups.
/// Resolves to true only when they pick the confirm action.
Future<bool> confirmGroupAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final bool? confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: AppText.heading2(title),
      content: AppText.body(message),
      actions: [
        AppButton.ghost(
          label: 'Cancel',
          onPressed: () => Navigator.of(dialogContext).pop(false),
        ),
        destructive
            ? AppButton.destructive(
                label: confirmLabel,
                onPressed: () => Navigator.of(dialogContext).pop(true),
              )
            : AppButton.primary(
                label: confirmLabel,
                onPressed: () => Navigator.of(dialogContext).pop(true),
              ),
      ],
    ),
  );
  return confirmed ?? false;
}
