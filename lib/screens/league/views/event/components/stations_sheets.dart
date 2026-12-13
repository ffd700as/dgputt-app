import 'dart:async';
import 'package:dgputt/design_system/app_button.dart';
import 'package:flutter/material.dart';

import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/league/views/event/components/stations_editor.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

/// Optional extra validator signature: return a list of human-readable errors.
/// If provided, it's run after basic name/uniqueness checks.
typedef StationsExtraValidate =
    List<String> Function(
      FormatConfig cfg,
      bool Function(int) isDistanceIndexValid,
    );

/// Read-only viewer
Future<void> showStationsViewerSheet(
  BuildContext context, {
  required String title,
  required String templateName,
  required FormatConfig templateConfig,
  required List<String> availableTags,
}) async {
  final settings = context.read<SettingsProvider>();
  final meterDistances = List<String>.from(settings.meterDstFull);
  final feetDistances = List<String>.from(settings.feetDstFull);

  return bottomSheetScrollcontrolled(
    context: context,
    header: title,
    height: .9,
    content: [
      Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AppText.bodySmall(templateName, fontWeight: FontWeight.bold),
              ],
            ),
            const VerticalGap.small(),
            AppText.bodySmall('${templateConfig.stations.length} stations'),
            const VerticalGap.small(),
            SizedBox(
              height: MediaQuery.sizeOf(context).height * .65,
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.only(top: 12.0),
                  child: StationsEditor(
                    initialConfig: templateConfig,
                    structureLocked: true,
                    meterDistances: meterDistances,
                    feetDistances: feetDistances,
                    availableTags: availableTags,
                    onChanged: (_) {}, // read-only
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

enum _StationsTemplateAction { save, saveAsNew, delete }

/// Editable sheet used by Admin/User/League screens.
/// Caller provides persistence via [onApply] (mandatory) and optionally [onSaveFormat]/[onSaveAsNew]/[onDelete].
Future<void> showStationsEditorSheet(
  BuildContext context, {
  required String title,
  required FormatConfig initial,
  required List<String> availableTags,
  required Set<String> existingNamesLower,
  required Future<void> Function(FormatConfig cfg) onApply,
  Future<void> Function(FormatConfig cfg)? onSaveFormat,
  Future<void> Function(FormatConfig cfg)? onSaveAsNew,
  Future<void> Function()? onDelete,
  Future<void> Function(FormatConfig cfg)? onChangedLive,
  StationsExtraValidate? validate,
  bool showApplyButton = true,
}) async {
  final settings = context.read<SettingsProvider>();
  final meterDistances = List<String>.from(settings.meterDstFull);
  final feetDistances = List<String>.from(settings.feetDstFull);

  bool isSaving = false;
  FormatConfig workingCfg = initial;

  Future<void> showErrorDialog(String msg) async {
    // Very small inline dialog to avoid depending on caller helpers.
    return showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: AppText.body('Error', context: context),
        content: Text(msg),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'OK',
              style: context.appText.body
                  .copyWith(fontWeight: FontWeight.bold)
                  .copyWith(color: context.appColors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }

  List<String> distancesForUnit(String unit) =>
      unit.toLowerCase().startsWith('m') ? meterDistances : feetDistances;

  bool validIndex(int i) {
    final distances = distancesForUnit(workingCfg.distanceUnit);
    return i == -1 || (i >= 0 && i < distances.length);
  }

  List<String> basicValidate(
    FormatConfig cfg, {
    bool includeNameUniqueness = true,
  }) {
    final errors = <String>[];
    final name = cfg.name.trim();

    if (name.isEmpty) {
      errors.add('Enter a format name.');
    } else if (includeNameUniqueness &&
        existingNamesLower.contains(name.toLowerCase())) {
      errors.add('A format with this name already exists.');
    }

    // Defensive checks on stations array and distance indexes
    final stations = cfg.stations;
    if (stations.isEmpty) {
      errors.add('At least one station is required.');
    }

    for (var sIdx = 0; sIdx < stations.length; sIdx++) {
      final s = stations[sIdx];

      // Putts per station should be positive
      if (s.putts <= 0) {
        errors.add('Station ${sIdx + 1}: Putts must be > 0.');
      }
    }

    return errors;
  }

  return bottomSheetScrollcontrolled(
    context: context,
    header: title,
    height: .9,
    content: [
      StatefulBuilder(
        builder: (ctx, setModalState) {
          Future<void> applyAction() async {
            // Ensure editor pushes latest text edits
            FocusScope.of(ctx).unfocus();
            await Future<void>.delayed(const Duration(milliseconds: 16));

            final errs = <String>[
              ...basicValidate(workingCfg, includeNameUniqueness: false),
              if (validate != null) ...validate(workingCfg, validIndex),
            ];
            if (errs.isNotEmpty) {
              await showErrorDialog(errs.join('\n'));
              return;
            }
            setModalState(() => isSaving = true);
            try {
              await onApply(workingCfg);
              if (!ctx.mounted) return;
              if (Navigator.canPop(ctx)) Navigator.pop(ctx);
            } catch (e) {
              if (!ctx.mounted) return;
              await showErrorDialog('Apply failed: $e');
            } finally {
              if (ctx.mounted) setModalState(() => isSaving = false);
            }
          }

          Future<void> saveAction() async {
            if (onSaveFormat == null) return;
            FocusScope.of(ctx).unfocus();
            await Future<void>.delayed(const Duration(milliseconds: 16));

            final name = workingCfg.name.trim();
            if (name.isEmpty) {
              await showErrorDialog('Enter a format name before saving.');
              return;
            }
            if (existingNamesLower.contains(name.toLowerCase())) {
              await showErrorDialog(
                'A format named "$name" already exists. Choose another name.',
              );
              return;
            }

            final errs = <String>[
              ...basicValidate(workingCfg, includeNameUniqueness: false),
              if (validate != null) ...validate(workingCfg, validIndex),
            ];
            if (errs.isNotEmpty) {
              await showErrorDialog(errs.join('\n'));
              return;
            }

            setModalState(() => isSaving = true);
            try {
              await onSaveFormat(workingCfg);
              if (!ctx.mounted) return;
              if (Navigator.canPop(ctx)) Navigator.pop(ctx);
            } catch (e) {
              if (!ctx.mounted) return;
              await showErrorDialog('Save failed: $e');
            } finally {
              if (ctx.mounted) setModalState(() => isSaving = false);
            }
          }

          Future<void> saveAsNewAction() async {
            if (onSaveAsNew == null) return;
            final name = workingCfg.name.trim();
            if (name.isEmpty) {
              await showErrorDialog('Enter a format name before saving.');
              return;
            }
            if (existingNamesLower.contains(name.toLowerCase())) {
              await showErrorDialog(
                'A format named "$name" already exists. Choose another name, or use "Save template" to update the existing one.',
              );
              return;
            }
            FocusScope.of(ctx).unfocus();
            await Future<void>.delayed(const Duration(milliseconds: 16));

            final errs = <String>[
              ...basicValidate(workingCfg),
              if (validate != null) ...validate(workingCfg, validIndex),
            ];
            if (errs.isNotEmpty) {
              await showErrorDialog(errs.join('\n'));
              return;
            }

            setModalState(() => isSaving = true);
            try {
              await onSaveAsNew(workingCfg);
              if (!ctx.mounted) return;
              if (Navigator.canPop(ctx)) Navigator.pop(ctx);
            } catch (e) {
              if (!ctx.mounted) return;
              await showErrorDialog('Save as New failed: $e');
            } finally {
              if (ctx.mounted) setModalState(() => isSaving = false);
            }
          }

          Future<void> deleteAction() async {
            if (onDelete == null) return;
            setModalState(() => isSaving = true);
            try {
              await onDelete();
              if (!ctx.mounted) return;
              if (Navigator.canPop(ctx)) Navigator.pop(ctx);
            } catch (e) {
              if (!ctx.mounted) return;
              await showErrorDialog('Delete failed: $e');
            } finally {
              if (ctx.mounted) setModalState(() => isSaving = false);
            }
          }

          return Padding(
            padding: const EdgeInsets.all(12.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header action: save icon with dropdown for template actions
                Row(
                  children: [
                    AppText.body(title, fontWeight: FontWeight.bold),
                    const Spacer(),
                    if (onSaveFormat != null ||
                        onSaveAsNew != null ||
                        onDelete != null)
                      PopupMenuButton<_StationsTemplateAction>(
                        tooltip: 'Template actions',
                        icon: const Icon(Icons.save_outlined),
                        onSelected: (action) async {
                          switch (action) {
                            case _StationsTemplateAction.save:
                              await saveAction();
                              break;
                            case _StationsTemplateAction.saveAsNew:
                              await saveAsNewAction();
                              break;
                            case _StationsTemplateAction.delete:
                              await deleteAction();
                              break;
                          }
                        },
                        itemBuilder: (ctx) {
                          final items =
                              <PopupMenuEntry<_StationsTemplateAction>>[];
                          if (onSaveFormat != null) {
                            items.add(
                              const PopupMenuItem(
                                value: _StationsTemplateAction.save,
                                child: Text('Save template'),
                              ),
                            );
                          }
                          if (onSaveAsNew != null) {
                            items.add(
                              const PopupMenuItem(
                                value: _StationsTemplateAction.saveAsNew,
                                child: Text('Save as New'),
                              ),
                            );
                          }
                          if (onDelete != null) {
                            items.add(const PopupMenuDivider());
                            items.add(
                              const PopupMenuItem(
                                value: _StationsTemplateAction.delete,
                                child: Text('Delete template'),
                              ),
                            );
                          }
                          return items;
                        },
                      ),
                    if (showApplyButton)
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          backgroundColor: context.appColors.success,
                          foregroundColor: context.appColors.surface,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                        ),
                        onPressed: () async => applyAction(),
                        icon: const Icon(Icons.check, size: 18),
                        label: AppText.body('Apply', context: context),
                      ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                const VerticalGap.small(),
                if (isSaving && showApplyButton)
                  AppButton.primary(
                    label: '',
                    isLoading: isSaving && showApplyButton,
                    onPressed: () {},
                  ),
                const VerticalGap.medium(),
                SizedBox(
                  height: MediaQuery.sizeOf(ctx).height * .65,
                  child: Theme(
                    data: Theme.of(ctx).copyWith(
                      visualDensity: const VisualDensity(
                        horizontal: -3,
                        vertical: -3,
                      ),
                      listTileTheme: const ListTileThemeData(
                        dense: true,
                        minVerticalPadding: 2,
                      ),
                    ),
                    child: SingleChildScrollView(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 12.0),
                        child: StationsEditor(
                          initialConfig: workingCfg,
                          structureLocked: false,
                          meterDistances: meterDistances,
                          feetDistances: feetDistances,
                          availableTags: availableTags,
                          // Prevent duplicate names in this scope (caller pre-computes)
                          existingNames: existingNamesLower,
                          onChanged: (cfg) {
                            setModalState(() {
                              workingCfg = cfg;
                            });
                            final handler = onChangedLive;
                            if (handler != null) {
                              handler(cfg);
                            }
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    ],
  );
}
