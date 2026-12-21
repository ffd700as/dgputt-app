import 'package:dgputt/design_system/app_button.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/screens/league/views/event/components/stations_editor.dart';
import 'package:dgputt/services/league/stations/format_config_service.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';

const String kStationsTemplateLastEventKey = '__stations_last_event__';
const String kStationsTemplateCreateNewKey = '__stations_create_new__';

class StationsTemplateListResult {
  const StationsTemplateListResult({
    required this.templates,
    this.selectedTemplateId,
  });

  final List<FormatTemplate> templates;
  final String? selectedTemplateId;
}

typedef StationsTemplateSaveHandler =
    Future<StationsTemplateListResult> Function(
      FormatConfig cfg, {
      String? existingTemplateId,
    });

typedef StationsTemplateDeleteHandler =
    Future<StationsTemplateListResult> Function(String templateId);

typedef StationsTemplateSelectionHandler = void Function(
  String? templateId,
  FormatConfig cfg,
);
typedef StationsConfigChangedHandler = void Function(FormatConfig cfg);

typedef StationsApplyHandler = Future<void> Function(FormatConfig cfg);

Future<void> showStationsFormatManager({
  required BuildContext context,
  required String title,
  required List<String> meterDistances,
  required List<String> feetDistances,
  required List<String> availableTags,
  required FormatConfig initialConfig,
  required List<FormatTemplate> templates,
  required bool hasPreviousConfig,
  FormatConfig? previousConfig,
  required String? selectedTemplateId,
  bool startWithCreateNew = false,
  required StationsTemplateSelectionHandler onTemplateSelected,
  required StationsConfigChangedHandler onConfigChanged,
  required StationsTemplateSaveHandler onSaveTemplate,
  required StationsTemplateDeleteHandler onDeleteTemplate,
  required StationsApplyHandler onApply,
  bool winConditionLocked = false,
  String applyLabel = 'Apply format to Event',
  String applyInfo =
      'Saves this configuration to the event immediately and closes the '
      'editor.',
}) async {
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => _StationsFormatManagerPage(
        title: title,
        meterDistances: meterDistances,
        feetDistances: feetDistances,
        availableTags: availableTags,
        initialConfig: initialConfig,
        templates: templates,
        hasPreviousConfig: hasPreviousConfig,
        previousConfig: previousConfig,
        selectedTemplateId: selectedTemplateId,
        startWithCreateNew: startWithCreateNew,
        onTemplateSelected: onTemplateSelected,
        onConfigChanged: onConfigChanged,
        onSaveTemplate: onSaveTemplate,
        onDeleteTemplate: onDeleteTemplate,
        onApply: onApply,
        winConditionLocked: winConditionLocked,
        applyLabel: applyLabel,
        applyInfo: applyInfo,
      ),
    ),
  );
}

class _StationsFormatManagerPage extends StatefulWidget {
  const _StationsFormatManagerPage({
    required this.title,
    required this.meterDistances,
    required this.feetDistances,
    required this.availableTags,
    required this.initialConfig,
    required this.templates,
    required this.hasPreviousConfig,
    required this.previousConfig,
    required this.selectedTemplateId,
    required this.startWithCreateNew,
    required this.onTemplateSelected,
    required this.onConfigChanged,
    required this.onSaveTemplate,
    required this.onDeleteTemplate,
    required this.onApply,
    required this.winConditionLocked,
    required this.applyLabel,
    required this.applyInfo,
  });

  final String title;
  final List<String> meterDistances;
  final List<String> feetDistances;
  final List<String> availableTags;
  final FormatConfig initialConfig;
  final List<FormatTemplate> templates;
  final bool hasPreviousConfig;
  final FormatConfig? previousConfig;
  final String? selectedTemplateId;
  final bool startWithCreateNew;
  final StationsTemplateSelectionHandler onTemplateSelected;
  final StationsConfigChangedHandler onConfigChanged;
  final StationsTemplateSaveHandler onSaveTemplate;
  final StationsTemplateDeleteHandler onDeleteTemplate;
  final StationsApplyHandler onApply;

  /// The event has other rounds: the win condition can't change.
  final bool winConditionLocked;

  final String applyLabel;
  final String applyInfo;

  @override
  State<_StationsFormatManagerPage> createState() =>
      _StationsFormatManagerPageState();
}

class _StationsFormatManagerPageState
    extends State<_StationsFormatManagerPage> {
  late FormatConfig _workingConfig;
  late List<FormatTemplate> _templates;
  late String? _activeSelection;
  late UniqueKey _editorKey;

  @override
  void initState() {
    super.initState();
    _workingConfig = widget.startWithCreateNew
        ? FormatConfig.starter()
        : _withAtLeastOneStation(widget.initialConfig);
    _templates = List<FormatTemplate>.from(widget.templates);
    _activeSelection = widget.startWithCreateNew
        ? kStationsTemplateCreateNewKey
        : (widget.selectedTemplateId ??
              (widget.hasPreviousConfig
                  ? kStationsTemplateLastEventKey
                  : null));
    _editorKey = UniqueKey();
  }

  FormatTemplate? _findTemplate(String id) {
    for (final tpl in _templates) {
      if (tpl.id == id) return tpl;
    }
    return null;
  }

  /// An empty config would show "1" in the station count dropdown while
  /// holding zero stations, and then fail validation on Apply. Seed one.
  FormatConfig _withAtLeastOneStation(FormatConfig cfg) {
    if (cfg.stations.isNotEmpty) return cfg;
    return cfg.copyWith(stations: FormatConfig.starter().stations);
  }

  /// Provider validation throws StateError; show its message without the
  /// "Bad state:" prefix.
  String _errorText(Object e) => e is StateError ? e.message : '$e';

  /// Returns true if the working config is valid; otherwise tells the user
  /// what to fix.
  bool _checkValid() {
    final int emptyPoints = _workingConfig.stations.indexWhere(
      (s) => s.weight < 0,
    );
    if (emptyPoints != -1) {
      showErrorSnackbar(
        'Points required',
        'Enter points per hit for station ${emptyPoints + 1}.',
        context,
      );
      return false;
    }
    final String? error = _workingConfig.validate();
    if (error == null) return true;
    showErrorSnackbar('Check the format', error, context);
    return false;
  }

  FormatConfig _configForSelection(String? selection) {
    if (selection == kStationsTemplateCreateNewKey) {
      return FormatConfig.starter();
    }
    if (selection == kStationsTemplateLastEventKey) {
      if (widget.hasPreviousConfig && widget.previousConfig != null) {
        return _withAtLeastOneStation(widget.previousConfig!);
      }
      return FormatConfig.starter();
    }
    if (selection == null) {
      return _workingConfig;
    }
    final tpl = _findTemplate(selection);
    final FormatConfig? cfg = tpl?.config;
    return cfg == null ? _workingConfig : _withAtLeastOneStation(cfg);
  }

  Future<void> _applySelection(String? value) async {
    if (value == null) return;
    if (value == kStationsTemplateLastEventKey &&
        (!widget.hasPreviousConfig || widget.previousConfig == null)) {
      showErrorSnackbar(
        'Unavailable',
        'There is no previous event format to load.',
        context,
      );
      return;
    }

    final FormatConfig cfg = _configForSelection(value);
    setState(() {
      _activeSelection = value;
      _workingConfig = cfg;
      _editorKey = UniqueKey();
    });
    widget.onConfigChanged(cfg);
    final String? templateId =
        (value == kStationsTemplateLastEventKey ||
            value == kStationsTemplateCreateNewKey)
        ? null
        : value;
    widget.onTemplateSelected(templateId, cfg);
  }

  Future<void> _handleSaveTemplate() async {
    final name = _workingConfig.name.trim();
    if (name.isEmpty) {
      showErrorSnackbar(
        'Missing name',
        'Enter a format name before saving.',
        context,
      );
      return;
    }
    if (!_checkValid()) return;

    final String lower = name.toLowerCase();
    String? existingId;
    for (final tpl in _templates) {
      if (!tpl.isUser || tpl.isGlobal) continue;
      if (tpl.name.trim().toLowerCase() == lower) {
        existingId = tpl.id;
        break;
      }
    }

    final StationsTemplateListResult result;
    try {
      result = await widget.onSaveTemplate(
        _workingConfig,
        existingTemplateId: existingId,
      );
    } catch (e) {
      if (mounted) {
        showErrorSnackbar('Could not save template', _errorText(e), context);
      }
      return;
    }
    if (!mounted) return;

    setState(() {
      _templates = result.templates;
      _activeSelection =
          result.selectedTemplateId ?? existingId ?? _activeSelection;
      if (_activeSelection != null) {
        final cfg = _configForSelection(_activeSelection);
        _workingConfig = cfg;
        widget.onTemplateSelected(_activeSelection, cfg);
        widget.onConfigChanged(cfg);
      }
      _editorKey = UniqueKey();
    });
  }

  Future<void> _handleDeleteActiveTemplate() async {
    final String? selection = _activeSelection;
    if (selection == null) return;
    final tpl = _findTemplate(selection);
    if (tpl == null || !tpl.isUser || tpl.isGlobal) return;

    final bool confirmed =
        await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Delete template?'),
            content: Text('This will remove "${tpl.name}" permanently.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Delete'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed) return;

    final result = await widget.onDeleteTemplate(selection);
    setState(() {
      _templates = result.templates;
      _activeSelection =
          result.selectedTemplateId ??
          (widget.hasPreviousConfig
              ? kStationsTemplateLastEventKey
              : (_templates.isNotEmpty ? _templates.first.id : null));
      if (_activeSelection != null) {
        _workingConfig = _configForSelection(_activeSelection);
        widget.onTemplateSelected(
          _activeSelection == kStationsTemplateLastEventKey
              ? null
              : _activeSelection,
          _workingConfig,
        );
      }
      _editorKey = UniqueKey();
    });
  }

  Future<void> _handleApply() async {
    if (!_checkValid()) return;
    try {
      await widget.onApply(_workingConfig);
    } catch (e) {
      if (mounted) {
        showErrorSnackbar('Could not apply format', _errorText(e), context);
      }
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  bool get _canDeleteSelection {
    final tpl = _activeSelection == null
        ? null
        : _findTemplate(_activeSelection!);
    if (tpl == null) return false;
    return tpl.isUser && !tpl.isGlobal;
  }

  List<DropdownMenuItem<String>> _templateItems() {
    final bool hasTemplates = _templates.isNotEmpty;
    final List<DropdownMenuItem<String>> items = [
      DropdownMenuItem<String>(
        value: kStationsTemplateCreateNewKey,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.add_circle_outline,
              size: 18,
              color: hasTemplates
                  ? context.appColors.secondary
                  : context.appColors.secondary,
            ),
            const HorizontalGap.small(),
            const Flexible(
              fit: FlexFit.loose,
              child: Text('Create new format', overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      ),
    ];
    if (widget.hasPreviousConfig) {
      items.add(
        DropdownMenuItem<String>(
          value: kStationsTemplateLastEventKey,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.history, size: 18, color: context.appColors.secondary),
              const HorizontalGap.small(),
              const Flexible(
                fit: FlexFit.loose,
                child: Text(
                  'Last event format',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      );
    }
    for (final tpl in _templates) {
      items.add(
        DropdownMenuItem<String>(
          value: tpl.id,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                tpl.isGlobal ? Icons.public : Icons.person,
                size: 18,
                color: tpl.isGlobal
                    ? context.appColors.secondary
                    : context.appColors.success,
              ),
              const HorizontalGap.small(),
              Flexible(
                fit: FlexFit.loose,
                child: Text(tpl.name, overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
        ),
      );
    }
    return items;
  }

  Widget _buildTemplatePicker() {
    final items = _templateItems();
    final bool selectionExists =
        _activeSelection != null &&
        items.any((item) => item.value == _activeSelection);
    final String? dropdownValue = selectionExists ? _activeSelection : null;
    return Padding(
      padding: context.appDimensions.paddingLarge,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppText.bodySmall('Stations format', fontWeight: FontWeight.bold),
          AppText.bodySmall(
            'Choose to start from a saved format template or create a new one.',
          ),
          Card(
            child: DropdownButton<String>(
              value: dropdownValue,
              isExpanded: true,
              underline: Container(),
              padding: context.appDimensions.paddingLarge,
              borderRadius: BorderRadius.circular(
                context.appDimensions.radiusSmall,
              ),
              hint: const Text('Select a stations format'),
              items: items,
              onChanged: _applySelection,
            ),
          ),
          if (_canDeleteSelection)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: TextButton.icon(
                onPressed: _handleDeleteActiveTemplate,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Delete template'),
              ),
            ),
        ],
      ),
    );
  }

  void _showActionInfo(String title, String message) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Got it',
              style: Theme.of(ctx).appText.body
                  .copyWith(fontWeight: FontWeight.bold)
                  .copyWith(color: context.appColors.secondary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionButtonRow({
    required Widget button,
    required VoidCallback onInfo,
  }) {
    return Row(
      children: [
        Expanded(child: button),
        const HorizontalGap.small(),
        IconButton(
          tooltip: 'What does this do?',
          icon: const Icon(Icons.info_outline),
          onPressed: onInfo,
        ),
      ],
    );
  }

  Widget _buildStickyActions() {
    final totalStations = _workingConfig.stations.length;
    final totalPutts = _workingConfig.totalPutts;
    return SafeArea(
      top: false,
      child: Container(
        width: double.infinity,
        padding: context.appDimensions.paddingCard,
        decoration: BoxDecoration(color: context.appColors.surface),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                AppText.bodySmall('Stations: $totalStations / 36'),
                const HorizontalGap.medium(),
                AppText.bodySmall('Total putts: $totalPutts'),
              ],
            ),
            const VerticalGap.small(),
            _actionButtonRow(
              button: AppButton.outlined(
                label: 'Save as template',
                onPressed: _handleSaveTemplate,
                icon: Icons.save,
              ),
              onInfo: () => _showActionInfo(
                'Save as template',
                'Adds this stations format to your template list so you can reuse it later. '
                    'Saving does not change the current event - use Apply once you are ready to use the format.',
              ),
            ),
            const VerticalGap.small(),
            _actionButtonRow(
              button: AppButton.primary(
                label: widget.applyLabel,
                onPressed: _handleApply,
                icon: Icons.check,
              ),
              onInfo: () => _showActionInfo('Apply format', widget.applyInfo),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: AppText.heading2(widget.title),
        leading: IconButton(
          icon: Icon(Icons.adaptive.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: Padding(
              padding: context.appDimensions.paddingLarge,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Part of the scroll content so it is there on open,
                    // when you pick a template, and scrolls out of the way
                    // while you work on stations.
                    _buildTemplatePicker(),
                    StationsEditor(
                      key: _editorKey,
                      initialConfig: _workingConfig,
                      structureLocked: false,
                      winConditionLocked: widget.winConditionLocked,
                      meterDistances: widget.meterDistances,
                      feetDistances: widget.feetDistances,
                      availableTags: widget.availableTags,
                      existingNames: const {},
                      onChanged: (cfg) {
                        setState(() => _workingConfig = cfg);
                        widget.onConfigChanged(cfg);
                      },
                    ),
                    const VerticalGap.large(),
                  ],
                ),
              ),
            ),
          ),
          // Hidden while the keyboard is open: you don't save mid-typing,
          // and the footer would otherwise sit on top of the field.
          if (MediaQuery.viewInsetsOf(context).bottom == 0)
            _buildStickyActions(),
        ],
      ),
    );
  }
}
