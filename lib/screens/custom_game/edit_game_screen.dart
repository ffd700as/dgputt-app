import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/custom_game.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/providers/custom_games_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/custom_game/delete_game.dart';
import 'package:dgputt/screens/custom_game/widgets/icon_picker.dart';
import 'package:dgputt/screens/custom_game/widgets/setup_fields.dart';
import 'package:dgputt/screens/custom_game/widgets/stations_section.dart';
import 'package:dgputt/screens/custom_game/widgets/way_section.dart';
import 'package:dgputt/utils/own_game_setup.dart';
import 'package:dgputt/utils/own_game_summary.dart';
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
  late final TextEditingController _description = TextEditingController(
    text: _game.description,
  );

  /// What is wrong with the settings, shown where they are.
  late GameFault? _fault = _game.fault;

  /// What is wrong with the name, shown by the field.
  String? _nameError;

  /// The stations as they were each time something else decided them, so
  /// trying another way to play doesn't lose any.
  final Map<StationPlan, List<StationDef>> _kept = {};

  final GlobalKey _nameKey = GlobalKey();
  final Map<GamePart, GlobalKey> _partKeys = {
    for (final part in GamePart.values) part: GlobalKey(),
  };

  bool _busy = false;
  bool _changed = false;

  bool get _isNew => widget.game == null;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  void _setConfig(FormatConfig config) => setState(() {
    final before = _game.config.stationPlan;
    final after = config.stationPlan;
    if (before != after) {
      _kept[before] = _game.config.stations;
      config = config.copyWith(
        stations: _kept[after] ?? _kept[StationPlan.free],
      );
      if (after == StationPlan.ladder && _kept[after] == null) {
        config = config.copyWith(stations: config.suggestedLadder);
      }
    }
    _game = _game.copyWith(config: config.withFittingStations);
    _fault = _game.fault;
    _changed = true;
  });

  void _change(CustomGame game) => setState(() {
    _game = game;
    _changed = true;
  });

  Future<void> _save() async {
    final name = _name.text.trim();
    final games = context.read<CustomGamesProvider>();
    final nameError = name.isEmpty
        ? 'Give the game a name'
        : games.nameTaken(name, except: _game.id)
        ? 'You already have a game with this name'
        : null;
    final fault = _fault;
    setState(() => _nameError = nameError);
    if (fault != null || nameError != null) {
      _show(fault == null ? _nameKey : _partKeys[fault.part]!);
      return;
    }
    await _run(() async {
      final saved = await games.save(
        _uid,
        _game
            .withName(name)
            .copyWith(description: _description.text.trim())
            .simplified(),
      );
      return (game: saved);
    });
  }

  Future<void> _delete() async {
    final deleted = await deleteCustomGame(
      context,
      // As it is stored, not with changes that aren't saved.
      widget.game!,
      onConfirmed: () {
        if (mounted) setState(() => _busy = true);
      },
    );
    if (!mounted) return;
    if (deleted) {
      Navigator.of(context).pop<EditGameResult>((game: null));
    } else {
      setState(() => _busy = false);
    }
  }

  String get _uid => FirebaseAuth.instance.currentUser!.uid;

  /// Scrolls to what has to be changed, once its message is there too.
  void _show(GlobalKey key) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final context = key.currentContext;
        if (context == null || !context.mounted) return;
        Scrollable.ensureVisible(
          context,
          alignment: 0.3,
          duration: context.appSpacing.animationDuration,
        );
      });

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
    final ok = await confirmDialog(
      context,
      title: 'Leave without saving?',
      message: 'Your changes will be lost.',
      action: 'Leave',
    );
    if (ok && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final distances = context.watch<SettingsProvider>().dst;
    final config = _game.config;
    final fault = _fault;
    // A part of the game, with what is wrong with it below.
    Widget part(GamePart part, Widget child) => Column(
      key: _partKeys[part],
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        child,
        if (fault != null && fault.part == part) ...[
          const VerticalGap.small(),
          SetupError(fault.text),
        ],
      ],
    );
    return PopScope(
      canPop: !_changed && !_busy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_busy) _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: AppText.heading2(_isNew ? 'Create game' : 'Edit game'),
        ),
        // Everything is laid out at once, so a mistake can be scrolled to.
        body: SingleChildScrollView(
          padding: context.appDimensions.paddingPage,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SetupHeading(number: 1, title: 'How do you play?'),
              const VerticalGap.small(),
              part(
                GamePart.way,
                WaySection(
                  config: config,
                  distances: distances,
                  choosing: _isNew,
                  onChanged: _setConfig,
                ),
              ),
              const VerticalGap.large(),
              SetupHeading(
                number: 2,
                title: 'Stations',
                trailing: stationsTotal(config),
              ),
              const VerticalGap.small(),
              part(
                GamePart.stations,
                StationsSection(
                  config: config,
                  distances: distances,
                  onChanged: _setConfig,
                ),
              ),
              part(GamePart.laps, const SizedBox.shrink()),
              const VerticalGap.large(),
              const SetupHeading(number: 3, title: 'Name it'),
              const VerticalGap.medium(),
              _nameRow(),
              const VerticalGap.small(),
              SetupCard(
                children: [
                  SetupExpander(
                    summary: [
                      _description.text.trim().isEmpty
                          ? 'No description'
                          : 'Description added',
                      _game.countInTotals
                          ? 'counts in Progress'
                          : 'not in Progress',
                    ].join(', '),
                    children: [_descriptionField(), _totalsSwitch()],
                  ),
                ],
              ),
              if (!_isNew) ...[
                const VerticalGap.large(),
                AppButton.destructive(
                  label: 'Delete game',
                  icon: Icons.delete_outline,
                  onPressed: _busy ? null : _delete,
                ),
              ],
            ],
          ),
        ),
        bottomNavigationBar: _SaveBar(
          config: config,
          complete: fault == null,
          busy: _busy,
          onSave: _save,
        ),
      ),
    );
  }

  Widget _nameRow() => Column(
    key: _nameKey,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconPicker(
            icon: _game.icon,
            color: _game.color,
            onIcon: (icon) => _change(_game.copyWith(icon: icon)),
            onColor: (color) => _change(_game.copyWith(color: color)),
          ),
          const HorizontalGap.small(),
          Expanded(
            child: TextField(
              controller: _name,
              maxLength: CustomGame.maxNameLength,
              maxLengthEnforcement: MaxLengthEnforcement.enforced,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Name'),
              onChanged: (_) => setState(() {
                _changed = true;
                _nameError = null;
              }),
            ),
          ),
        ],
      ),
      if (_nameError case final error?) SetupError(error),
    ],
  );

  Widget _descriptionField() => Padding(
    padding: context.appDimensions.paddingCard,
    child: TextField(
      controller: _description,
      minLines: 1,
      maxLines: 5,
      maxLength: CustomGame.maxDescriptionLength,
      maxLengthEnforcement: MaxLengthEnforcement.enforced,
      textCapitalization: TextCapitalization.sentences,
      decoration: const InputDecoration(
        labelText: 'Description (optional)',
        helperText: 'Shown with the rules when you play.',
      ),
      onChanged: (_) => setState(() => _changed = true),
    ),
  );

  Widget _totalsSwitch() => SetupSwitch(
    label: 'Count in Progress totals',
    help: 'Rounds are always listed in your profile.',
    value: _game.countInTotals,
    onChanged: (v) => _change(_game.copyWith(countInTotals: v)),
  );
}

/// The save button, below what the game comes to with the settings it has.
class _SaveBar extends StatelessWidget {
  const _SaveBar({
    required this.config,
    required this.complete,
    required this.busy,
    required this.onSave,
  });

  final FormatConfig config;

  /// Whether the settings make a game, so it can be summed up.
  final bool complete;
  final bool busy;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final page = context.appDimensions.paddingPage;
    final summary = ownGameSummary(config);
    return Material(
      color: colors.surface,
      elevation: 8,
      child: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: page.left,
            vertical: context.appSpacing.verticalSm,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (complete) ...[
                Text.rich(
                  TextSpan(
                    text: summary.goal,
                    style: context.appText.bodySmall.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                    children: [
                      TextSpan(
                        text: ' ${summary.facts}',
                        style: context.appText.bodySmall,
                      ),
                    ],
                  ),
                ),
                const VerticalGap.small(),
              ],
              AppButton.primary(
                label: 'Save game',
                onPressed: onSave,
                isLoading: busy,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
