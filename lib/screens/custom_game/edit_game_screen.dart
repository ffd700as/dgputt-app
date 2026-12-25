import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/custom_game.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/providers/custom_games_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/custom_game/widgets/icon_picker.dart';
import 'package:dgputt/screens/league/views/event/components/stations_editor.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// What the player did in [EditGameScreen]: [game] as saved, or null when it
/// was deleted.
typedef EditGameResult = ({CustomGame? game});

/// Makes a new practice game, or changes [game].
class EditGameScreen extends StatefulWidget {
  const EditGameScreen({super.key, this.game});

  final CustomGame? game;

  @override
  State<EditGameScreen> createState() => _EditGameScreenState();
}

class _EditGameScreenState extends State<EditGameScreen> {
  late CustomGame _game = widget.game ?? CustomGame.draft();
  late final TextEditingController _name = TextEditingController(
    text: _game.name,
  );

  /// Why the game can't be saved, shown by the save button.
  String? _error;
  bool _busy = false;
  bool _changed = false;

  bool get _isNew => widget.game == null;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _setConfig(FormatConfig config) => setState(() {
    _game = _game.copyWith(config: config);
    _changed = true;
    _error = null;
  });

  Future<void> _save() async {
    final name = _name.text.trim();
    final games = context.read<CustomGamesProvider>();
    final error = name.isEmpty
        ? 'Give the game a name'
        : games.nameTaken(name, except: _game.id)
        ? 'You already have a game with this name'
        : _game.withName(name).config.validate();
    setState(() => _error = error);
    if (error != null) return;
    await _run(() async {
      final saved = await games.save(_uid, _game.withName(name));
      return (game: saved);
    });
  }

  Future<void> _delete() async {
    final games = context.read<CustomGamesProvider>();
    final ok = await _confirm(
      title: 'Delete ${_game.name}?',
      message: 'Rounds you have played stay in your statistics.',
      action: 'Delete',
    );
    if (!ok || !mounted) return;
    await _run(() async {
      await games.delete(_uid, _game);
      return (game: null);
    });
  }

  String get _uid => FirebaseAuth.instance.currentUser!.uid;

  /// Runs [action] and leaves with its result, or stays and says it failed.
  Future<void> _run(Future<EditGameResult> Function() action) async {
    setState(() => _busy = true);
    try {
      final result = await action();
      if (mounted) Navigator.of(context).pop(result);
    } catch (error) {
      debugPrint('Custom game not changed: $error');
      if (!mounted) return;
      setState(() => _busy = false);
      showErrorSnackbar(
        'Not saved',
        'Check your connection and try again.',
        context,
      );
    }
  }

  Future<void> _leave() async {
    final ok = await _confirm(
      title: 'Leave without saving?',
      message: 'Your changes will be lost.',
      action: 'Leave',
    );
    if (ok && mounted) Navigator.of(context).pop();
  }

  Future<bool> _confirm({
    required String title,
    required String message,
    required String action,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: AppText.heading2(title),
          content: AppText.body(message),
          actions: [
            AppButton.text(
              label: 'Cancel',
              onPressed: () => Navigator.of(dialog).pop(false),
            ),
            AppButton.destructive(
              label: action,
              onPressed: () => Navigator.of(dialog).pop(true),
            ),
          ],
        ),
      ) ??
      false;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final settings = context.watch<SettingsProvider>();
    return PopScope(
      canPop: !_changed && !_busy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_busy) _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: AppText.heading2(_isNew ? 'Create game' : 'Edit game'),
          actions: [
            if (!_isNew)
              IconButton(
                tooltip: 'Delete game',
                icon: const Icon(Icons.delete_outline),
                onPressed: _busy ? null : _delete,
              ),
          ],
        ),
        body: ListView(
          padding: context.appDimensions.paddingPage,
          children: [
            TextField(
              controller: _name,
              maxLength: CustomGame.maxNameLength,
              maxLengthEnforcement: MaxLengthEnforcement.enforced,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Name'),
              onChanged: (_) => setState(() {
                _changed = true;
                _error = null;
              }),
            ),
            const VerticalGap.small(),
            AppText.body('Icon', fontWeight: FontWeight.bold),
            const VerticalGap.small(),
            IconPicker(
              selected: _game.icon,
              onChanged: (icon) => setState(() {
                _game = _game.copyWith(icon: icon);
                _changed = true;
              }),
            ),
            const VerticalGap.small(),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: AppText.body('Count in Progress totals'),
              subtitle: AppText.bodySmall(
                'Rounds are always listed in your profile.',
                color: colors.textMuted,
              ),
              value: _game.countInTotals,
              onChanged: (v) => setState(() {
                _game = _game.copyWith(countInTotals: v);
                _changed = true;
              }),
            ),
            const VerticalGap.small(),
            StationsEditor(
              personalGame: true,
              initialConfig: _game.config,
              structureLocked: false,
              meterDistances: settings.meterDstFull,
              feetDistances: settings.feetDstFull,
              availableTags: const [],
              onChanged: _setConfig,
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: context.appDimensions.paddingPage,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_error case final error?) ...[
                  AppText.bodySmall(error, color: colors.error),
                  const VerticalGap.small(),
                ],
                AppButton.primary(
                  label: 'Save game',
                  onPressed: _save,
                  isLoading: _busy,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
