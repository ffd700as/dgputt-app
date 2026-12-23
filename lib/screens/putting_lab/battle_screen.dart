import 'dart:async';

import 'package:dgputt/components/full_width_toggle_buttons.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/putter.dart';
import 'package:dgputt/providers/putting_lab/putting_lab_provider.dart';
import 'package:dgputt/screens/putting_lab/battle_result_screen.dart';
import 'package:dgputt/screens/putting_lab/widgets/battle_standings.dart';
import 'package:dgputt/screens/putting_lab/widgets/lab_widgets.dart';
import 'package:dgputt/screens/putting_lab/widgets/putting_lab_app_bar.dart';
import 'package:dgputt/services/putting_lab/putter_battle.dart';
import 'package:dgputt/services/putting_lab/putting_lab_service.dart';
import 'package:dgputt/services/putting_lab/unfinished_battles.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Scores a battle. The standings are the score sheet: putt with every
/// putter, tap the ones that missed (or went in), save the round.
class BattleScreen extends StatefulWidget {
  const BattleScreen({
    super.key,
    required this.battle,
    this.battleId,
    required this.putters,
    required this.service,
  });

  /// A new one, or one the player has left.
  final PutterBattle battle;

  /// What the battle has been kept under, null for a new one.
  final String? battleId;

  /// By id.
  final Map<String, Putter> putters;
  final PuttingLabService service;

  @override
  State<BattleScreen> createState() => _BattleScreenState();
}

class _BattleScreenState extends State<BattleScreen> {
  late final UnfinishedBattle _unfinished = (
    id: widget.battleId ?? widget.service.newBattleKey(),
    battle: widget.battle,
  );
  PutterBattle get _battle => widget.battle;

  /// Runs while the rows move, so a tap can't hit the wrong putter.
  Timer? _sorting;

  bool get _locked => _sorting?.isActive ?? false;

  @override
  void dispose() {
    _sorting?.cancel();
    super.dispose();
  }

  void _change(VoidCallback change) {
    if (_locked) return;
    setState(change);
    _keep();
  }

  /// The player can leave, or lose the app, at any time.
  void _keep() => context
      .read<PuttingLabProvider>()
      .keepBattle(widget.service.uid, _unfinished, widget.putters.values)
      .catchError((Object e) => debugPrint('Battle not kept: $e'));

  void _changeStandings(VoidCallback change) {
    if (_locked) return;
    setState(() {
      final List<String> before = _order;
      change();
      if (!listEquals(before, _order) &&
          !MediaQuery.disableAnimationsOf(context)) {
        _sorting = Timer(BattleStandings.sortTime, () => setState(() {}));
      }
    });
    _keep();
  }

  List<String> get _order => [
    for (final BattleStanding s in _battle.standings) s.putterId,
  ];

  String get _saveLabel {
    final int missed = _battle.missedCount;
    if (missed == 0) return 'Save, all in';
    if (missed == _battle.putterCount) return 'Save, all missed';
    return _battle.tap == BattleTap.misses
        ? 'Save, $missed missed'
        : 'Save, ${_battle.putterCount - missed} in';
  }

  /// Asks what to do with a battle under way. One without a saved round has
  /// nothing to finish or keep.
  Future<void> _leave() async {
    if (_battle.rounds == 0) return Navigator.pop(context);
    final _Leave? choice = await showModalBottomSheet<_Leave>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.appColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(context.appDimensions.radiusSheet),
        ),
      ),
      builder: (_) =>
          _LeaveSheet(rounds: _battle.rounds, isOver: _battle.isOver),
    );
    if (!mounted) return;
    switch (choice) {
      case _Leave.finish:
        _showResult();
      case _Leave.exit:
        Navigator.pop(context);
      case null:
        break;
    }
  }

  void _showResult() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute<void>(
        builder: (_) => BattleResultScreen(
          record: _battle.toRecord(_unfinished.id),
          battle: _battle,
          putters: widget.putters,
          service: widget.service,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool over = _battle.isOver;
    return PopScope(
      canPop: _battle.rounds == 0,
      onPopInvokedWithResult: (bool didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        appBar: PuttingLabAppBar(
          title: over
              ? 'after ${_battle.rounds} rounds'
              : 'round ${_battle.rounds + 1} of ${_battle.plannedRounds}',
          showInfo: true,
        ),
        body: SafeArea(
          child: Padding(
            padding: context.appDimensions.paddingPage.copyWith(
              top: context.appSpacing.verticalMd,
              bottom: context.appSpacing.verticalSm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FullWidthToggleButtons<BattleTap>(
                  values: BattleTap.values,
                  selected: _battle.tap,
                  labelOf: (BattleTap tap) => switch (tap) {
                    BattleTap.misses => 'Tap misses',
                    BattleTap.hits => 'Tap hits',
                  },
                  onChanged: (BattleTap tap) =>
                      _change(() => _battle.chooseTap(tap)),
                ),
                const VerticalGap.small(),
                Expanded(
                  child: SingleChildScrollView(
                    child: BattleStandings(
                      battle: _battle,
                      putters: widget.putters,
                      onTap: over || _locked
                          ? null
                          : (String id) => _change(() => _battle.toggle(id)),
                    ),
                  ),
                ),
                const VerticalGap.small(),
                if (over)
                  AppButton.primary(
                    label: 'See the champion',
                    icon: Icons.emoji_events,
                    onPressed: _showResult,
                  )
                else
                  AppButton.primary(
                    label: _saveLabel,
                    onPressed: () => _changeStandings(_battle.saveRound),
                  ),
                const VerticalGap.small(),
                Row(
                  children: [
                    Expanded(
                      child: AppButton.text(
                        label: 'Undo round',
                        icon: Icons.undo,
                        disabled: !_battle.canUndo,
                        onPressed: () => _changeStandings(_battle.undoRound),
                      ),
                    ),
                    Expanded(
                      child: AppButton.text(
                        label: 'Exit',
                        icon: Icons.logout,
                        onPressed: _leave,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum _Leave { finish, exit }

class _LeaveSheet extends StatelessWidget {
  const _LeaveSheet({required this.rounds, required this.isOver});

  final int rounds;
  final bool isOver;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: context.appDimensions.paddingPage,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: context.appSpacing.verticalMd,
        children: [
          AppText.heading1('Exit the battle?'),
          AppText.body(
            'Exit now and carry on later from Putting Lab, on this phone. Or '
            'finish it, and the result after ${labCount(rounds, 'round')} '
            'counts.',
          ),
          AppButton.primary(
            label: 'Exit and come back later',
            onPressed: () => Navigator.pop(context, _Leave.exit),
          ),
          AppButton.outlined(
            label: 'Finish battle',
            icon: Icons.flag,
            onPressed: () => Navigator.pop(context, _Leave.finish),
          ),
          AppButton.text(
            label: isOver ? 'Cancel' : 'Keep putting',
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    ),
  );
}
