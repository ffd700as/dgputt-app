import 'dart:async';

import 'package:dgputt/components/full_width_toggle_buttons.dart';
import 'package:dgputt/components/games/exit_dialog.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/putter.dart';
import 'package:dgputt/screens/putting_lab/battle_result_screen.dart';
import 'package:dgputt/screens/putting_lab/widgets/battle_standings.dart';
import 'package:dgputt/screens/putting_lab/widgets/putting_lab_app_bar.dart';
import 'package:dgputt/services/putting_lab/putter_battle.dart';
import 'package:dgputt/services/putting_lab/putting_lab_service.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

/// Scores a battle. The standings are the score sheet: putt with every
/// putter, tap the ones that missed (or went in), save the round.
class BattleScreen extends StatefulWidget {
  const BattleScreen({
    super.key,
    required this.newBattle,
    required this.putters,
    required this.service,
  });

  /// Also used to defend the title with the same putters.
  final PutterBattle Function() newBattle;

  /// By id.
  final Map<String, Putter> putters;
  final PuttingLabService service;

  @override
  State<BattleScreen> createState() => _BattleScreenState();
}

class _BattleScreenState extends State<BattleScreen> {
  late final PutterBattle _battle = widget.newBattle();

  /// Runs while the rows move, so a tap can't hit the wrong putter.
  Timer? _sorting;

  bool get _locked => _sorting?.isActive ?? false;

  @override
  void dispose() {
    _sorting?.cancel();
    super.dispose();
  }

  void _change(VoidCallback change) {
    if (!_locked) setState(change);
  }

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

  Future<void> _finishNow() async {
    final int rounds = _battle.rounds;
    final bool? finish = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialog) => AlertDialog(
        title: AppText.heading2('Finish now?'),
        content: AppText.body(
          'The result after $rounds ${rounds == 1 ? 'round' : 'rounds'} '
          'counts.',
        ),
        actions: [
          AppButton.text(
            label: 'Keep putting',
            onPressed: () => Navigator.pop(dialog, false),
          ),
          AppButton.primary(
            label: 'Finish',
            onPressed: () => Navigator.pop(dialog, true),
          ),
        ],
      ),
    );
    if (finish == true && mounted) _showResult();
  }

  void _showResult() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute<void>(
        builder: (_) => BattleResultScreen(
          battle: _battle,
          putters: widget.putters,
          service: widget.service,
          newBattle: widget.newBattle,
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
        if (!didPop) showExitDialog(context);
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
                        label: 'Finish now',
                        icon: Icons.flag,
                        disabled: _battle.rounds == 0 || over,
                        onPressed: _finishNow,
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
