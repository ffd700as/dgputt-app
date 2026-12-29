import 'dart:math' as math;

import 'package:dgputt/components/games/share/share_card_shell.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/battle_entry.dart';
import 'package:material_ui/material_ui.dart';

/// A line on the card: [part] is how far its bar goes, 0 to 1.
typedef LabShareRow = ({
  BattleEntry entry,
  int place,
  double part,
  String value,
});

/// A finished battle or comparison as a share card: every option, best
/// first. Sizes are pixels on the card's own canvas, like the other cards'.
class LabShareCard extends StatelessWidget {
  const LabShareCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.rows,
    required this.date,
    this.flag,
  });

  final String title;
  final String subtitle;

  /// Best first.
  final List<LabShareRow> rows;
  final DateTime date;
  final String? flag;

  /// What the rows share, so that ten putters fit as well as three.
  static const double _rowsHeight = 900;
  static const double _tallestRow = 180;
  static const double _gap = 8;

  /// From this height there is room for the plastic under the mold.
  static const double _twoLines = 92;

  @override
  Widget build(BuildContext context) =>
      ShareCardShell(date: date, flag: flag, contentBuilder: _content);

  Widget _content(BuildContext context) {
    final double height = math.min(
      _tallestRow,
      _rowsHeight / rows.length - _gap,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title.toUpperCase(),
          textAlign: TextAlign.center,
          style: context.appText.heading2.copyWith(
            fontWeight: FontWeight.w700,
            fontSize: 64,
            height: 1.1,
            letterSpacing: 5,
            color: context.gameColors.puttingLab,
          ),
        ),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: context.appText.body.copyWith(
            fontWeight: FontWeight.w600,
            fontSize: 42,
            color: context.appColors.textMuted,
          ),
        ),
        const VerticalGap.medium(),
        for (final LabShareRow row in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: _gap),
            child: _row(context, row, height),
          ),
      ],
    );
  }

  Widget _row(BuildContext context, LabShareRow row, double height) {
    final BattleEntry entry = row.entry;
    final bool alone = entry.secondLine.isEmpty;
    final Color accent = context.gameColors.puttingLab;
    final Color text = context.appColors.textPrimary;
    final bool twoLines = height >= _twoLines;
    final double size = twoLines ? height * 0.38 : height * 0.6;
    final TextStyle strong = context.appText.heading2.copyWith(
      fontWeight: FontWeight.w700,
      fontSize: size,
      height: 1.15,
      color: text,
    );
    final TextStyle small = context.appText.body.copyWith(
      fontSize: size * 0.68,
      height: 1.15,
      color: context.appColors.textMuted,
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: SizedBox(
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: accent.withValues(alpha: 0.06)),
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: row.part,
              child: ColoredBox(
                color: accent.withValues(alpha: row.place == 1 ? 0.32 : 0.16),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Row(
                children: [
                  SizedBox(
                    width: 92,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: row.place == 1
                          ? Icon(
                              Icons.emoji_events,
                              color: accent,
                              size: size * 1.1,
                            )
                          : Text('${row.place}', style: strong),
                    ),
                  ),
                  Expanded(
                    child: twoLines
                        ? Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                entry.shortName,
                                style: strong,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (!alone)
                                Text(
                                  entry.secondLine,
                                  style: small,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                            ],
                          )
                        : Text.rich(
                            TextSpan(
                              text: entry.shortName,
                              style: strong,
                              children: [
                                TextSpan(
                                  text: alone ? '' : '  ${entry.secondLine}',
                                  style: small,
                                ),
                              ],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                  ),
                  const HorizontalGap.medium(),
                  Text(
                    row.value,
                    style: strong.copyWith(
                      fontSize: twoLines ? size * 1.35 : size,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
