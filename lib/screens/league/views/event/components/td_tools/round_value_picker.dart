import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Picks the putts (StormPutt) or the distance (Cornhole) of round [round]
/// (0-based) and saves it for that round only.
Future<void> pickRoundValue(
  BuildContext context,
  LeagueEventProvider event,
  int round,
) async {
  final bool cornhole = event.eventFormat == EventFormat.cornhole;
  final Map<int, String> options = cornhole
      ? context.read<SettingsProvider>().dst.asMap()
      : const <int, String>{18: '18 putts', 36: '36 putts'};
  final int? current = event.activeEvent?.roundValueFor(round);

  final int? picked = await showDialog<int>(
    context: context,
    builder: (dialogContext) => SimpleDialog(
      title: AppText.heading2(
        'Round ${round + 1} ${cornhole ? 'distance' : 'putts'}',
      ),
      children: [
        for (final MapEntry<int, String> option in options.entries)
          SimpleDialogOption(
            onPressed: () => Navigator.of(dialogContext).pop(option.key),
            child: Row(
              children: [
                Expanded(
                  child: AppText.body(
                    option.value,
                    fontWeight: option.key == current ? FontWeight.bold : null,
                  ),
                ),
                if (option.key == current)
                  Icon(Icons.check, color: dialogContext.appColors.success),
              ],
            ),
          ),
      ],
    ),
  );
  if (picked == null || picked == current) return;

  try {
    await event.updateRoundValue(rounds: [round], value: picked);
  } catch (e) {
    if (!context.mounted) return;
    showErrorSnackbar(
      'Not changed',
      e is StateError ? e.message : 'Could not save. Try again.',
      context,
    );
  }
}
