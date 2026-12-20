import 'dart:math' as math;

import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/screens/league/views/event/views/register_score/components/win_condition_sign_row.dart';
import 'package:dgputt/services/league/stations/station_guide_service.dart';
import 'package:material_ui/material_ui.dart';

/// Below the station drawing: the putts as putters with their points,
/// bonuses and the most points, or in a Gauntlet what the makes lead to.
/// The distance is in the drawing, so it isn't here.
class StationInfographic extends StatelessWidget {
  const StationInfographic({super.key, required this.guide});

  final StationGuide guide;

  @override
  Widget build(BuildContext context) {
    final List<GauntletRule> rules = guide.gauntletRules;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (rules.isEmpty)
          _PuttRowView(row: guide.putts)
        else
          for (final (int i, GauntletRule rule) in rules.indexed) ...[
            if (i > 0) const VerticalGap.small(),
            _GauntletRuleRow(
              rule: rule,
              putts: guide.putts.putts,
              first: i == 0,
            ),
          ],
        for (final StationNote note in guide.notes) ...[
          const VerticalGap.small(),
          _NoteRow(note: note),
        ],
      ],
    );
  }
}

/// A putter seen from above: a filled disc with a rim, and what a make is
/// worth in the middle. A missed one is left empty.
class _Putter extends StatelessWidget {
  const _Putter({required this.size, this.value = '', this.made = true});

  final double size;
  final String value;
  final bool made;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final Color ink = colors.textPrimary;
    final Color text = made ? colors.onPrimary : ink;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: made ? colors.primary : colors.surface,
        border: Border.all(color: ink, width: size / 14),
      ),
      alignment: Alignment.center,
      child: Container(
        width: size * 0.62,
        height: size * 0.62,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: text.withValues(alpha: 0.35),
            width: math.max(1, size / 32),
          ),
        ),
        alignment: Alignment.center,
        child: value.isEmpty
            ? null
            : Padding(
                padding: EdgeInsets.all(size * 0.05),
                child: FittedBox(child: AppText.heading2(value, color: text)),
              ),
      ),
    );
  }
}

class _PuttRowView extends StatelessWidget {
  const _PuttRowView({required this.row});

  final PuttRow row;

  static const double _gap = 8;

  @override
  Widget build(BuildContext context) {
    final int? max = row.max;
    final colors = context.appColors;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        // The most points sit in a column of their own on the right.
        final double maxWidth = max == null ? 0 : 76;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: c.maxWidth - maxWidth,
              child: _putters(context, c.maxWidth - maxWidth - _gap),
            ),
            if (max != null)
              Container(
                width: maxWidth,
                decoration: BoxDecoration(
                  border: Border(
                    left: BorderSide(color: colors.textPrimary, width: 1.5),
                  ),
                ),
                child: Column(
                  children: [
                    AppText.bodySmall('Max', color: colors.textMuted),
                    AppText.heading1('$max'),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _putters(BuildContext context, double width) {
    final int n = row.putts;
    if (n == 0) return const SizedBox.shrink();
    // Up to six in a row; more go on further rows of the same length.
    final int rows = (n / 6).ceil();
    final int perRow = (n / rows).ceil();
    final double size = math.min(48, (width - _gap * (perRow - 1)) / perRow);
    final double rowWidth = size * perRow + _gap * (perRow - 1);
    final int? first = row.firstBonus;
    final int? last = row.lastBonus;
    final int? all = row.allBonus;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int r = 0; r < rows; r++) ...[
          if (r > 0) const VerticalGap.small(),
          Row(
            children: [
              for (int i = r * perRow; i < math.min(n, (r + 1) * perRow); i++)
                Padding(
                  padding: EdgeInsets.only(
                    right: i == (r + 1) * perRow - 1 ? 0 : _gap,
                  ),
                  child: _Putter(size: size, value: row.values[i]),
                ),
            ],
          ),
        ],
        if (first != null || last != null) ...[
          const VerticalGap.small(),
          if (n > 1)
            SizedBox(
              width: math.max(rowWidth, 0),
              child: Wrap(
                alignment: first == null
                    ? WrapAlignment.end
                    : WrapAlignment.spaceBetween,
                spacing: _gap,
                runSpacing: _gap,
                children: [
                  if (first != null) _Pill(text: '+$first first'),
                  if (last != null) _Pill(text: '+$last last'),
                ],
              ),
            )
          else
            Wrap(
              spacing: _gap,
              runSpacing: _gap,
              children: [
                if (first != null) _Pill(text: '+$first first'),
                if (last != null) _Pill(text: '+$last last'),
              ],
            ),
        ],
        if (all != null) ...[
          const VerticalGap.small(),
          if (n > 1)
            _Bracket(width: rowWidth, text: '+$all all')
          else
            _Pill(text: '+$all all'),
        ],
      ],
    );
  }
}

/// A bonus: a few words in an outlined pill.
class _Pill extends StatelessWidget {
  const _Pill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final EdgeInsets small = context.appDimensions.paddingSmall;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: small.left,
        vertical: small.top / 4,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: colors.textPrimary, width: 1.5),
      ),
      child: AppText.bodySmall(text),
    );
  }
}

/// A bracket under every putter with the all-made bonus on it.
class _Bracket extends StatelessWidget {
  const _Bracket({required this.width, required this.text});

  final double width;
  final String text;

  @override
  Widget build(BuildContext context) {
    final BorderSide side = BorderSide(
      color: context.appColors.textPrimary,
      width: 1.5,
    );
    return SizedBox(
      width: width,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            bottom: 12,
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border(left: side, right: side, bottom: side),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: _Pill(text: text),
          ),
        ],
      ),
    );
  }
}

class _GauntletRuleRow extends StatelessWidget {
  const _GauntletRuleRow({
    required this.rule,
    required this.putts,
    required this.first,
  });

  final GauntletRule rule;
  final int putts;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final IconData icon = switch (rule.move) {
      GauntletMove.onward => Icons.arrow_forward,
      GauntletMove.finish => Icons.flag,
      GauntletMove.stay => Icons.replay,
      GauntletMove.back => Icons.arrow_back,
      GauntletMove.toStart => Icons.first_page,
    };
    // Many putts shrink to fit the box, 3 px of padding each included.
    final double size = putts <= 4 ? 22 : 92 / putts - 3;
    return Row(
      children: [
        SizedBox(
          width: putts <= 4 ? putts * (size + 3) : 92,
          child: Row(
            children: [
              for (int i = 0; i < putts; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 3),
                  child: _Putter(size: size, made: i < rule.made),
                ),
            ],
          ),
        ),
        const HorizontalGap.small(),
        Icon(
          icon,
          size: 22,
          color: rule.move == GauntletMove.finish
              ? colors.primary
              : colors.textPrimary,
        ),
        const HorizontalGap.small(),
        Expanded(
          child: AppText.body(
            rule.text,
            fontWeight: first ? FontWeight.w600 : null,
          ),
        ),
      ],
    );
  }
}

class _NoteRow extends StatelessWidget {
  const _NoteRow({required this.note});

  final StationNote note;

  @override
  Widget build(BuildContext context) {
    final WinConditionSymbol? symbol = note.symbol;
    return Row(
      children: [
        if (symbol != null) ...[
          WinConditionSymbolIcon(symbol: symbol, size: 22),
          const HorizontalGap.small(),
        ],
        Expanded(child: AppText.body(note.text)),
      ],
    );
  }
}
