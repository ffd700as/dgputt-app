import 'dart:async';

import 'package:dgputt/components/center_loading.dart';
import 'package:dgputt/components/default_dialog.dart';
import 'package:dgputt/components/success_snackbar.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/screens/league/views/event/components/stations_sheets.dart';
import 'package:dgputt/services/league/stations/format_config_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

/// Simple admin screen for **Global Station Formats**.
///
/// • Lists all global templates
/// • Tap item to **edit**
/// • Tap info icon to **view** (read-only)
/// • **+ FAB** to create a new template
class StationFormatsAdmin extends StatefulWidget {
  const StationFormatsAdmin({super.key});

  @override
  State<StationFormatsAdmin> createState() => _StationFormatsAdminState();
}

class _StationFormatsAdminState extends State<StationFormatsAdmin> {
  final _service = FormatConfigService();

  bool _isLoading = true;
  List<FormatTemplate> _templates = <FormatTemplate>[];
  List<String> _globalTags = const <String>[];
  Timer? _refreshDebounce;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _refreshDebounce?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      final list = await _service.loadGlobalTemplates();
      final tags = await _service.loadGlobalTags();
      if (!mounted) return;
      setState(() {
        list.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
        _templates = list;
        _globalTags = tags;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _err(context, 'Failed to load formats: $e');
    }
  }

  void _openViewer(FormatTemplate tpl) {
    showStationsViewerSheet(
      context,
      title: 'View Format',
      templateName: tpl.name,
      templateConfig: tpl.config,
      availableTags: _globalTags,
    );
  }

  void _openEditor({FormatTemplate? existing}) {
    final workingCfg = existing?.config ?? FormatConfig.empty(name: '');
    final existingNamesLc = _templates
        .where((t) => existing == null || t.id != existing.id)
        .map((t) => t.name.toLowerCase())
        .toSet();

    Future<void> saveTemplate(
      FormatConfig cfg, {
      required bool saveAsNew,
    }) async {
      await _service.saveGlobalTemplate(
        templateId: saveAsNew ? null : existing?.id,
        name: cfg.name.trim(),
        config: cfg,
      );

      if (!mounted) return;
      final String msg = saveAsNew
          ? 'Template saved as new'
          : (existing == null ? 'Template created' : 'Template updated');
      _ok(context, msg);
      await _load();
    }

    showStationsEditorSheet(
      context,
      title: existing == null ? 'Create Format' : 'Edit Format',
      initial: workingCfg,
      availableTags: _globalTags,
      existingNamesLower: existingNamesLc,
      onApply: (cfg) async {
        final name = cfg.name.trim();
        final errs = _service.validate(cfg);
        if (name.isEmpty) {
          _err(context, 'Enter a format name');
          return;
        }
        if (errs.isNotEmpty) {
          _err(context, errs.join('\n'));
          return;
        }
        await _service.saveGlobalTemplate(
          templateId: existing?.id,
          name: name,
          config: cfg,
        );
        if (!mounted) return;
        _ok(
          context,
          existing == null ? 'Template created' : 'Template updated',
        );
        await _load();
      },
      onSaveFormat: (cfg) async => saveTemplate(cfg, saveAsNew: false),
      onSaveAsNew: (cfg) async => saveTemplate(cfg, saveAsNew: true),
      onDelete: existing == null
          ? null
          : () async {
              final confirmed =
                  await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Delete format'),
                      content: const Text(
                        'Deleting this global format will remove it for all admins. This action cannot be undone. Continue?',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(ctx).pop(false),
                          child: const Text('Cancel'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.of(ctx).pop(true),
                          child: const Text('Delete'),
                        ),
                      ],
                    ),
                  ) ??
                  false;
              if (!confirmed) return;
              await _service.deleteGlobalTemplate(templateId: existing.id);
              if (!mounted) return;
              _ok(context, 'Template deleted');
              await _load();
            },
      validate: (cfg, isIdxValid) =>
          _service.validate(cfg, isDistanceIndexValid: isIdxValid),
      showApplyButton: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return const CenterLoading();

    return Scaffold(
      appBar: AppBar(
        title: AppText.heading2('Station Formats'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () {
              if (_refreshDebounce?.isActive ?? false) {
                _refreshDebounce!.cancel();
              }
              _refreshDebounce = Timer(
                const Duration(milliseconds: 300),
                _load,
              );
            },
            icon: Icon(Icons.refresh, color: context.appColors.textPrimary),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: context.appColors.secondary,
        onRefresh: _load,
        child: _templates.isEmpty
            ? ListView(
                padding: const EdgeInsets.all(24.0),
                children: [
                  Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppText.bodySmall(
                          'No global station formats yet',
                          fontWeight: FontWeight.bold,
                        ),
                        const VerticalGap.small(),
                        AppText.body(
                          'Tap the + button to create your first format.',
                        ),
                      ],
                    ),
                  ),
                ],
              )
            : ListView.separated(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8.0,
                  vertical: 8.0,
                ),
                itemCount: _templates.length,
                separatorBuilder: (_, __) => const Divider(height: 8),
                itemBuilder: (context, i) {
                  final t = _templates[i];
                  return ListTile(
                    title: AppText.heading1(t.name),
                    subtitle: Text('${t.config.stations.length} stations'),
                    onTap: () => _openEditor(existing: t),
                    trailing: IconButton(
                      tooltip: 'View',
                      icon: Icon(
                        Icons.info_outline,
                        color: context.appColors.secondary,
                      ),
                      onPressed: () => _openViewer(t),
                    ),
                  );
                },
              ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openEditor(),
        child: const Icon(Icons.add),
      ),
    );
  }

  void _ok(BuildContext context, String msg) {
    showSuccessSnackbar('Success', msg, context);
  }

  void _err(BuildContext context, String msg) {
    showDefaultDialog(
      context: context,
      title: 'Error',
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
    );
  }
}
