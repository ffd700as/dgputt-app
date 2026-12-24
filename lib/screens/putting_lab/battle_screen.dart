import 'dart:math' as math;

import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/battle_entry.dart';
import 'package:dgputt/providers/putting_lab/putting_lab_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/putting_lab/battle_result_screen.dart';
import 'package:dgputt/screens/putting_lab/widgets/battle_row.dart';
import 'package:dgputt/screens/putting_lab/widgets/battle_standings.dart';
import 'package:dgputt/screens/putting_lab/widgets/lab_widgets.dart';
import 'package:dgputt/screens/putting_lab/widgets/putting_lab_app_bar.dart';
import 'package:dgputt/screens/putting_lab/widgets/set_widgets.dart';
import 'package:dgputt/services/putting_lab/putter_battle.dart';
import 'package:dgputt/services/putting_lab/putting_lab_service.dart';
import 'package:dgputt/services/putting_lab/unfinished_battles.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Scores a battle. With putters the standings are the score sheet: throw them
/// all, tap the misses (or hits), save the round. Anything else is putted one
/// set at a time, with the standings below.
class BattleScreen extends StatefulWidget {
  const BattleScreen({
    super.key,
    required this.battle,
    this.battleId,
    required this.entries,
    required this.service,
  });

  /// A new one, or one the player has left.
  final PutterBattle battle;

  /// What the battle has been kept under, null for a new one.
  final String? battleId;

  /// By id.
  final Map<String, BattleEntry> entries;
  final PuttingLabService service;

  @override
  State<BattleScreen> createState() => _BattleScreenState();
}

class _BattleScreenState extends State<BattleScreen> with SortLock {
  late final UnfinishedBattle _unfinished = (
    id: widget.battleId ?? widget.service.newBattleKey(),
    battle: widget.battle,
  );
  PutterBattle get _battle => widget.battle;

  void _change(VoidCallback change) {
    if (locked) return;
    setState(change);
    _keep();
  }

  /// The player can leave, or lose the app, at any time.
  void _keep() => context
      .read<PuttingLabProvider>()
      .keepBattle(widget.service.uid, _unfinished)
      .catchError((Object e) => debugPrint('Battle not kept: $e'));

  void _changeStandings(VoidCallback change) {
    if (locked) return;
    changeOrder(() => _order, change);
    _keep();
  }

  /// The standings, or the order of the setup while they are hidden.
  List<String> get _order => _battle.hidden
      ? _battle.putterIds
      : [for (final BattleStanding s in _battle.standings) s.putterId];

  Map<String, RowScore> get _scores => {
    for (final BattleStanding s in _battle.standings)
      s.putterId: (
        place: s.place,
        hits: s.hits,
        part: s.hits / (_battle.plannedRounds * _battle.puttsEach),
      ),
  };

  /// Asks what to do with a battle under way. One that has not started has
  /// nothing to keep.
  Future<void> _leave() async {
    if (!_battle.hasStarted) return Navigator.pop(context);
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
          entries: widget.entries,
          service: widget.service,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool over = _battle.isOver;
    return PopScope(
      canPop: !_battle.hasStarted,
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
        body: _battle.bySets ? _setBySet() : _allAtOnce(),
      ),
    );
  }

  Widget _allAtOnce() {
    final bool over = _battle.isOver;
    return SafeArea(
      child: Padding(
        padding: context.appDimensions.paddingPage.copyWith(
          top: context.appSpacing.verticalMd,
          bottom: context.appSpacing.verticalSm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: context.appSpacing.verticalSm,
          children: [
            Expanded(
              child: TapSheet(
                order: _order,
                entries: {
                  for (final String id in _battle.putterIds)
                    id: widget.entries[id]!,
                },
                scores: _battle.hidden ? null : _scores,
                taps: _battle.taps,
                onTap: over || locked
                    ? null
                    : (String id) => _change(() => _battle.tapOn(id)),
                onChoose: (BattleTap tap) =>
                    _change(() => _battle.chooseTap(tap)),
                note: _battle.hidden ? _hiddenNote() : null,
              ),
            ),
            if (over)
              _champion()
            else
              AppButton.primary(
                label: _battle.taps.saveLabel,
                onPressed: () => _changeStandings(_battle.saveRound),
              ),
            _links('Undo round'),
          ],
        ),
      ),
    );
  }

  Widget _setBySet() {
    final PutterBattle battle = _battle;
    final bool over = battle.isOver;
    final String distance = context
        .watch<SettingsProvider>()
        .dst[battle.distanceIndex];
    final String undo = battle.puttsEach == 1 ? 'Undo putt' : 'Undo set';
    return SafeArea(
      top: false,
      // The keys reach the bottom themselves.
      bottom: over,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: context.appDimensions.paddingPage.copyWith(
                top: context.appSpacing.verticalMd,
                bottom: context.appSpacing.verticalSm,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!over) ...[
                    LabNext(
                      option: battle.turns[battle.turn].option,
                      name: widget
                          .entries[battle.putterIds[battle
                              .turns[battle.turn]
                              .option]]!
                          .name,
                      above:
                          'Set ${battle.turn + 1} of ${battle.putterCount}. '
                          'Next up',
                      below:
                          '${labCount(battle.puttsEach, 'putt')} from '
                          '$distance',
                    ),
                    const VerticalGap.medium(),
                    _turns(),
                    const VerticalGap.medium(),
                  ],
                  if (battle.hidden)
                    _hiddenNote()
                  else
                    SetStandings(
                      title: 'After ${labCount(battle.rounds, 'round')}',
                      puttsEach: battle.rounds * battle.puttsEach,
                      order: _order,
                      names: {
                        for (final String id in battle.putterIds)
                          id: widget.entries[id]!.name,
                      },
                      scores: _scores,
                    ),
                  if (over) ...[const VerticalGap.medium(), _champion()],
                  const VerticalGap.small(),
                  _links(undo),
                ],
              ),
            ),
          ),
          if (!over)
            SetPad(
              putts: battle.puttsEach,
              // Nothing here to hit by mistake while the standings move.
              onHits: (int hits) => _change(() => battle.addSet(hits)),
            ),
        ],
      ),
    );
  }

  /// The sets of this round, as many as there is room for.
  Widget _turns() {
    const int room = 4;
    final turns = _battle.turns;
    final int first = (_battle.turn - 1).clamp(
      0,
      math.max(0, turns.length - room),
    );
    return Row(
      spacing: context.appSpacing.verticalXs,
      children: [
        for (final (int i, turn) in turns.indexed)
          if (i >= first && i < first + room)
            Expanded(
              child: SetChip(
                option: turn.option,
                text: turn.hits == null
                    ? ''
                    : '${turn.hits} of ${_battle.puttsEach}',
                isNow: i == _battle.turn,
              ),
            ),
      ],
    );
  }

  Widget _hiddenNote() => AppText.bodySmall(
    _battle.isOver
        ? 'All rounds are done. Ready to see who won?'
        : 'The leaderboard is hidden until the last round.',
  );

  Widget _champion() => AppButton.primary(
    label: 'See the champion',
    icon: Icons.emoji_events,
    onPressed: _showResult,
  );

  Widget _links(String undo) => Row(
    children: [
      Expanded(
        child: AppButton.text(
          label: undo,
          icon: Icons.undo,
          disabled: !_battle.canUndo,
          onPressed: () => _battle.bySets
              ? _change(_battle.undo)
              : _changeStandings(_battle.undo),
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
  );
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
            'Exit now and carry on later from Putting Lab, on this phone.'
            '${rounds == 0 ? '' : ' Or finish it, and the result after '
                      '${labCount(rounds, 'round')} counts.'}',
          ),
          AppButton.primary(
            label: 'Exit and come back later',
            onPressed: () => Navigator.pop(context, _Leave.exit),
          ),
          // Without a full round there is no result.
          if (rounds > 0)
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
