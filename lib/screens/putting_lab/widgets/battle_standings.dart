import 'dart:async';

import 'package:dgputt/components/full_width_toggle_buttons.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/models/battle_entry.dart';
import 'package:dgputt/screens/putting_lab/widgets/battle_row.dart';
import 'package:dgputt/screens/putting_lab/widgets/lab_option.dart';
import 'package:dgputt/services/putting_lab/round_taps.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

/// Everyone's score, best first. When a round changes the order, the bars grow
/// first and then the rows move to their new places.
class SortedRows extends StatefulWidget {
  const SortedRows({
    super.key,
    required this.order,
    required this.height,
    required this.gap,
    required this.rowOf,
  });

  /// The ids, from the top.
  final List<String> order;

  /// Of one row, and between two.
  final double height;
  final double gap;
  final Widget Function(String id, Duration barDuration) rowOf;

  static const Duration barTime = Duration(milliseconds: 350);
  static const Duration sortTime = Duration(milliseconds: 1200);

  @override
  State<SortedRows> createState() => _SortedRowsState();
}

class _SortedRowsState extends State<SortedRows> {
  /// Rows that moved up last, drawn above the ones they pass.
  Set<String> _climbing = const {};

  @override
  void didUpdateWidget(SortedRows old) {
    super.didUpdateWidget(old);
    final Set<String> climbing = {
      for (final (int i, String id) in widget.order.indexed)
        if (i < old.order.indexOf(id)) id,
    };
    if (climbing.isNotEmpty) _climbing = climbing;
  }

  @override
  Widget build(BuildContext context) {
    final double step = widget.height + widget.gap;
    final bool still = MediaQuery.disableAnimationsOf(context);
    final List<String> order = widget.order;
    return SizedBox(
      height: step * order.length,
      child: Stack(
        children: [
          for (final bool climbing in const [false, true])
            for (final (int place, String id) in order.indexed)
              if (_climbing.contains(id) == climbing)
                AnimatedPositioned(
                  key: ValueKey<String>(id),
                  duration: still ? Duration.zero : SortedRows.sortTime,
                  curve: const Interval(0.29, 1, curve: Curves.easeInOut),
                  top: place * step,
                  left: 0,
                  right: 0,
                  height: widget.height,
                  child: widget.rowOf(
                    id,
                    still ? Duration.zero : SortedRows.barTime,
                  ),
                ),
        ],
      ),
    );
  }
}

/// Holds taps back while rows move, so they can't hit the wrong putter.
mixin SortLock<T extends StatefulWidget> on State<T> {
  Timer? _sorting;

  bool get locked => _sorting?.isActive ?? false;

  /// Runs [change], and waits when it gives [order] another order.
  void changeOrder(List<String> Function() order, VoidCallback change) {
    if (locked) return;
    setState(() {
      final List<String> before = order();
      change();
      if (!listEquals(before, order()) &&
          !MediaQuery.disableAnimationsOf(context)) {
        _sorting = Timer(SortedRows.sortTime, () => setState(() {}));
      }
    });
  }

  @override
  void dispose() {
    _sorting?.cancel();
    super.dispose();
  }
}

/// The score sheet of a round where all putters are thrown at once.
class TapSheet extends StatelessWidget {
  const TapSheet({
    super.key,
    required this.order,
    required this.entries,
    required this.scores,
    required this.taps,
    required this.onTap,
    required this.onChoose,
    this.note,
  });

  /// The ids, from the top.
  final List<String> order;

  /// By id, in the order of the setup.
  final Map<String, BattleEntry> entries;

  /// By id, null while the results are hidden.
  final Map<String, RowScore>? scores;
  final RoundTaps taps;

  /// Null while the rows can't be tapped.
  final ValueChanged<String>? onTap;
  final ValueChanged<BattleTap> onChoose;

  /// Between what to tap and the rows.
  final Widget? note;

  /// Up to this many fit with the plastic under the name.
  static const int _roomy = 6;

  @override
  Widget build(BuildContext context) {
    final bool compact = order.length > _roomy;
    final List<String> options = [...entries.keys];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: context.appSpacing.verticalSm,
      children: [
        FullWidthToggleButtons<BattleTap>(
          values: BattleTap.values,
          selected: taps.tap,
          labelOf: (BattleTap tap) => switch (tap) {
            BattleTap.misses => 'Tap misses',
            BattleTap.hits => 'Tap hits',
          },
          onChanged: onChoose,
        ),
        ?note,
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              children: [
                SortedRows(
                  order: order,
                  height: MediaQuery.textScalerOf(context)
                      .scale(compact ? 44 : 72),
                  gap: compact
                      ? context.appSpacing.verticalXs
                      : context.appSpacing.verticalSm,
                  rowOf: (String id, Duration barDuration) => BattleRow(
                    id: id,
                    entry: entries[id]!,
                    option: options.indexOf(id),
                    score: scores?[id],
                    taps: taps,
                    compact: compact,
                    barDuration: barDuration,
                    onTap: onTap == null ? null : () => onTap!(id),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.shuffle,
                      size: 20,
                      color: context.gameColors.puttingLab,
                    ),
                    const HorizontalGap.small(),
                    Flexible(
                      child: AppText.bodySmall('Mix the putters as you throw.'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The standings beside sets, where nothing is tapped in them.
class SetStandings extends StatelessWidget {
  const SetStandings({
    super.key,
    required this.title,
    required this.puttsEach,
    required this.order,
    required this.names,
    required this.scores,
  });

  /// `After 3 rounds`.
  final String title;

  /// With each option so far.
  final int puttsEach;

  /// The ids, best first.
  final List<String> order;

  /// By id, in the order of the setup.
  final Map<String, String> names;
  final Map<String, RowScore> scores;

  @override
  Widget build(BuildContext context) {
    final List<String> options = [...names.keys];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: context.appSpacing.verticalSm,
      children: [
        Row(
          children: [
            Expanded(
              child: AppText.bodySmall(title, fontWeight: FontWeight.bold),
            ),
            const HorizontalGap.small(),
            AppText.bodySmall('Hits of $puttsEach'),
          ],
        ),
        SortedRows(
          order: order,
          height: MediaQuery.textScalerOf(context).scale(44),
          gap: context.appSpacing.verticalXs,
          rowOf: (String id, Duration barDuration) =>
              _row(context, options.indexOf(id), id, barDuration),
        ),
      ],
    );
  }

  Widget _row(BuildContext context, int option, String id, Duration duration) {
    final RowScore score = scores[id]!;
    return Semantics(
      label: '${names[id]}, ${score.hits} hits, place ${score.place}',
      excludeSemantics: true,
      child: Material(
        color: context.appColors.surface,
        borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedFractionallySizedBox(
              duration: duration,
              curve: Curves.easeOut,
              alignment: Alignment.centerLeft,
              widthFactor: score.part,
              child: ColoredBox(
                color: context.gameColors.puttingLab.withValues(alpha: 0.24),
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: context.appSpacing.verticalMd,
              ),
              child: Row(
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 20),
                    child: AppText.body(
                      '${score.place}',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const HorizontalGap.small(),
                  LabOptionBadge(option, size: 20),
                  const HorizontalGap.small(),
                  Expanded(
                    child: AppText.body(
                      names[id]!,
                      fontWeight: FontWeight.bold,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const HorizontalGap.small(),
                  AppText.heading2('${score.hits}'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
