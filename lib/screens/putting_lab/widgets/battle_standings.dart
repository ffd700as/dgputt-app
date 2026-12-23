import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/models/battle_entry.dart';
import 'package:dgputt/screens/putting_lab/widgets/battle_row.dart';
import 'package:dgputt/services/putting_lab/putter_battle.dart';
import 'package:material_ui/material_ui.dart';

/// The standings of a battle. When a round changes them, the bars grow first
/// and then the rows move to their new places.
class BattleStandings extends StatefulWidget {
  const BattleStandings({
    super.key,
    required this.battle,
    required this.entries,
    required this.onTap,
  });

  final PutterBattle battle;

  /// By id.
  final Map<String, BattleEntry> entries;

  /// Null while the rows can't be tapped.
  final ValueChanged<String>? onTap;

  static const Duration barTime = Duration(milliseconds: 350);
  static const Duration sortTime = Duration(milliseconds: 1200);

  /// Up to this many fit with the plastic under the name.
  static const int _roomy = 6;

  @override
  State<BattleStandings> createState() => _BattleStandingsState();
}

class _BattleStandingsState extends State<BattleStandings> {
  List<String> _order = const [];
  Set<String> _climbing = const {};

  /// Rows that moved up are drawn above the ones they pass.
  void _follow(List<String> order) {
    if (_order.isNotEmpty) {
      final Set<String> climbing = {
        for (final (int i, String id) in order.indexed)
          if (i < _order.indexOf(id)) id,
      };
      if (climbing.isNotEmpty) _climbing = climbing;
    }
    _order = order;
  }

  @override
  Widget build(BuildContext context) {
    final PutterBattle battle = widget.battle;
    final List<BattleStanding> standings = battle.standings;
    _follow([for (final BattleStanding s in standings) s.putterId]);

    final bool compact = standings.length > BattleStandings._roomy;
    final double height = MediaQuery.textScalerOf(context)
        .scale(compact ? 44 : 72);
    final double step =
        height +
        (compact
            ? context.appSpacing.verticalXs
            : context.appSpacing.verticalSm);
    final bool still = MediaQuery.disableAnimationsOf(context);

    final List<(int, BattleStanding)> drawn = [
      for (final (int, BattleStanding) row in standings.indexed)
        if (!_climbing.contains(row.$2.putterId)) row,
      for (final (int, BattleStanding) row in standings.indexed)
        if (_climbing.contains(row.$2.putterId)) row,
    ];

    return SizedBox(
      height: step * standings.length,
      child: Stack(
        children: [
          for (final (int place, BattleStanding standing) in drawn)
            AnimatedPositioned(
              key: ValueKey<String>(standing.putterId),
              duration: still ? Duration.zero : BattleStandings.sortTime,
              curve: const Interval(0.29, 1, curve: Curves.easeInOut),
              top: place * step,
              left: 0,
              right: 0,
              height: height,
              child: BattleRow(
                entry: widget.entries[standing.putterId]!,
                standing: standing,
                plannedRounds: battle.plannedRounds,
                missed: battle.missed(standing.putterId),
                tapped:
                    battle.missed(standing.putterId) ==
                    (battle.tap == BattleTap.misses),
                compact: compact,
                barDuration: still ? Duration.zero : BattleStandings.barTime,
                onTap: widget.onTap == null
                    ? null
                    : () => widget.onTap!(standing.putterId),
              ),
            ),
        ],
      ),
    );
  }
}
