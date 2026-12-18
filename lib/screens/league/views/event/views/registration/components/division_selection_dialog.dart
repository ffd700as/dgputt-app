import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:material_ui/material_ui.dart';

Future<String?> pickDivisionForEvent({
  required BuildContext context,
  required LeagueEventProvider provider,
  String? initialDivision,
}) async {
  if (!provider.divisionsEnabled) return null;
  final List<String> divisions = provider.divisions;
  if (divisions.isEmpty) return null;

  final String seed =
      (initialDivision != null &&
          divisions.contains(initialDivision.toUpperCase()))
      ? initialDivision.toUpperCase()
      : divisions.first;

  return showDialog<String>(
    context: context,
    builder: (ctx) {
      String selected = seed;
      return AlertDialog(
        title: AppText.body('Select Division', context: ctx),
        content: StatefulBuilder(
          builder: (dialogCtx, setState) => SingleChildScrollView(
            child: RadioGroup<String>(
              groupValue: selected,
              onChanged: (val) {
                if (val != null) setState(() => selected = val);
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ...divisions.map(
                    (code) => RadioListTile<String>(
                      value: code,
                      activeColor: dialogCtx.appColors.secondary,
                      title: AppText.bodySmall(
                        code,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: AppText.body(
              'Cancel',
              fontWeight: FontWeight.bold,
              color: ctx.appColors.textMuted,
            ),
          ),
          AppButton.primary(
            label: 'Confirm',
            onPressed: () => Navigator.pop(ctx, selected),
          ),
        ],
      );
    },
  );
}
