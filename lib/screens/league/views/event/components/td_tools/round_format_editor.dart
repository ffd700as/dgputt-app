import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/components/success_snackbar.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/league/views/event/components/stations_format_manager.dart';
import 'package:dgputt/screens/league/views/event/components/stations_sheets.dart';
import 'package:dgputt/services/league/stations/format_config_service.dart';
import 'package:dgputt/services/league/stations/round_format_groups.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Opens the stations editor for [rounds] (0-based) of [event]. Only those
/// rounds change.
Future<void> editRoundFormat(
  BuildContext context,
  LeagueEventProvider event, {
  required List<int> rounds,
  String? title,
}) async {
  final SettingsProvider settings = context.read<SettingsProvider>();
  final List<String> meterDistances = List<String>.from(settings.meterDstFull);
  final List<String> feetDistances = List<String>.from(settings.feetDstFull);
  final FormatConfigService service = FormatConfigService();

  final (List<FormatTemplate> loaded, List<String> tags) = await (
    _templates(service),
    _tags(service),
  ).wait;
  if (!context.mounted) return;

  final String label = roundsLabel(rounds);
  List<FormatTemplate> templates = loaded;
  String? selected;
  StationsTemplateListResult result() => StationsTemplateListResult(
    templates: templates,
    selectedTemplateId: selected,
  );

  await showStationsFormatManager(
    context: context,
    title: title ?? '$label format',
    applyLabel: 'Use for ${label.toLowerCase()}',
    applyInfo: 'Saves this format for ${label.toLowerCase()} right away.',
    meterDistances: meterDistances,
    feetDistances: feetDistances,
    availableTags: tags,
    initialConfig:
        event.formatConfigForRound(rounds.first) ??
        FormatConfig.empty(name: 'Stations'),
    templates: templates,
    hasPreviousConfig: false,
    selectedTemplateId: null,
    winConditionLocked: event.winConditionLockedFor(rounds),
    onTemplateSelected: (id, _) => selected = id,
    onConfigChanged: (_) {},
    onSaveTemplate: (cfg, {existingTemplateId}) async {
      final String? uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) throw StateError('Sign in to save templates.');
      final String rawName = cfg.name.trim();
      final String name = rawName.isEmpty ? 'Stations' : rawName;
      selected = await service.saveUserTemplate(
        uid: uid,
        templateId: existingTemplateId,
        name: name,
        config: cfg,
      );
      templates = await service.loadAllVisibleTemplates(uid);
      if (context.mounted) {
        showSuccessSnackbar('Saved', '"$name" template saved.', context);
      }
      return result();
    },
    onDeleteTemplate: (id) async {
      final String? uid = FirebaseAuth.instance.currentUser?.uid;
      try {
        if (uid == null) throw StateError('Sign in to delete templates.');
        await service.deleteUserTemplate(uid: uid, templateId: id);
        templates = await service.loadAllVisibleTemplates(uid);
        selected = templates.isEmpty ? null : templates.first.id;
        if (context.mounted) {
          showSuccessSnackbar('Deleted', 'Template removed.', context);
        }
      } catch (e) {
        if (context.mounted) {
          showErrorSnackbar(
            'Unable to delete template',
            e is StateError ? e.message : 'Please try again.',
            context,
          );
        }
      }
      return result();
    },
    onApply: (cfg) => event.updateRoundFormat(
      rounds: rounds,
      config: cfg,
      isDistanceIndexValid: (i) {
        final List<String> distances =
            cfg.distanceUnit.toLowerCase().startsWith('m')
            ? meterDistances
            : feetDistances;
        return i == -1 || (i >= 0 && i < distances.length);
      },
    ),
  );
}

/// Shows round [round]'s (0-based) format without changing it.
Future<void> viewRoundFormat(
  BuildContext context,
  LeagueEventProvider event,
  int round,
) async {
  final FormatConfig? format = event.formatConfigForRound(round);
  if (format == null) return;
  await showStationsViewerSheet(
    context,
    title: 'Round ${round + 1} format',
    templateName: format.name,
    templateConfig: format,
    availableTags: const <String>[],
  );
}

/// The editor still works without templates or tags, as with no connection.
Future<List<FormatTemplate>> _templates(FormatConfigService service) async {
  final String? uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null) return const <FormatTemplate>[];
  try {
    return await service.loadAllVisibleTemplates(uid);
  } catch (e) {
    if (kDebugMode) debugPrint('Loading station templates failed: $e');
    return const <FormatTemplate>[];
  }
}

Future<List<String>> _tags(FormatConfigService service) async {
  try {
    return await service.loadGlobalTags();
  } catch (e) {
    if (kDebugMode) debugPrint('Loading station tags failed: $e');
    return const <String>[];
  }
}
