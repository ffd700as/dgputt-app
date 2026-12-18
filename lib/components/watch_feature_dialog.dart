import 'dart:io';

import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _watchFeatureDialogSeenKey = 'watchFeatureDialogSeen';

/// Shows a one-time dialog introducing the Apple Watch companion app.
///
/// Only shown on iOS. Once dismissed, a flag is stored in shared
/// preferences so the dialog is never shown again.
Future<void> showWatchFeatureDialogIfNeeded(BuildContext context) async {
  if (kIsWeb || !Platform.isIOS) return;

  final prefs = await SharedPreferences.getInstance();
  if (prefs.getBool(_watchFeatureDialogSeenKey) ?? false) return;
  if (!context.mounted) return;

  await showDialog(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      final colors = dialogContext.appColors;
      return AlertDialog(
        title: Row(
          children: [
            Icon(Icons.watch, color: colors.primary),
            SizedBox(width: dialogContext.appSpacing.verticalSm),
            Expanded(
              child: AppText.heading2(
                'dgputt on Apple Watch',
                context: dialogContext,
                color: colors.textPrimary,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppText.body(
              'You can now play your rounds straight from your wrist! '
              'Apple Watch scoring is available for:',
              context: dialogContext,
              color: colors.textPrimary,
            ),
            const VerticalGap.small(),
            const _WatchGameRow(name: 'Stormputt'),
            const _WatchGameRow(name: 'Twenty'),
            const _WatchGameRow(name: 'Fifty'),
            const _WatchGameRow(name: 'JYLY'),
            const _WatchGameRow(name: 'Frøysa'),
            const _WatchGameRow(name: 'Hundred'),
            const VerticalGap.small(),
            AppText.bodySmall(
              'Start a round directly from the watch app, or open one of '
              'these games on your phone and it shows up on your watch. '
              'Scores are saved to your profile either way.\n\n'
              'More games are in the works and will be added over time.',
              context: dialogContext,
              color: colors.textMuted,
            ),
          ],
        ),
        actions: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppButton.primary(
                label: 'Got it',
                onPressed: () => Navigator.of(dialogContext).pop(),
              ),
            ],
          ),
        ],
      );
    },
  );

  await prefs.setBool(_watchFeatureDialogSeenKey, true);
}

class _WatchGameRow extends StatelessWidget {
  final String name;
  const _WatchGameRow({required this.name});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Icon(Icons.check_circle, size: 18, color: colors.success),
          SizedBox(width: context.appSpacing.verticalSm),
          AppText.body(
            name,
            context: context,
            fontWeight: FontWeight.w600,
            color: colors.textPrimary,
          ),
        ],
      ),
    );
  }
}
