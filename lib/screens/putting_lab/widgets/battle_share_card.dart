import 'dart:math' as math;

import 'package:dgputt/components/games/share/share_card_shell.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/battle_entry.dart';
import 'package:dgputt/services/putting_lab/putter_battle.dart';
import 'package:material_ui/material_ui.dart';

/// A finished battle as a share card: every putter and its hits, best
/// first. Sizes are pixels on the card's own canvas, like the other cards'.
class BattleShareCard extends StatelessWidget {
  const BattleShareCard({
    super.key,
    required this.title,
    required this.standings,
    required this.entries,
    required this.rounds,
    required this.distance,
    required this.date,
    this.flag,
  });

  final String title;
  final List<BattleStanding> standings;
  final Map<String, BattleEntry> entries;

  /// Putts with each putter.
  final int rounds;
  final String distance;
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
      _rowsHeight / standings.length - _gap,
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
          'Hits out of $rounds from $distance',
          textAlign: TextAlign.center,
          style: context.appText.body.copyWith(
            fontWeight: FontWeight.w600,
            fontSize: 42,
            color: context.appColors.textMuted,
          ),
        ),
        const VerticalGap.medium(),
        for (final BattleStanding s in standings)
          Padding(
            padding: const EdgeInsets.only(bottom: _gap),
            child: _row(context, s, height),
          ),
      ],
    );
  }

  Widget _row(BuildContext context, BattleStanding standing, double height) {
    final BattleEntry entry = entries[standing.putterId]!;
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
              widthFactor: rounds == 0 ? 0 : standing.hits / rounds,
              child: ColoredBox(
                color: accent.withValues(
                  alpha: standing.place == 1 ? 0.32 : 0.16,
                ),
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
                      child: standing.place == 1
                          ? Icon(
                              Icons.emoji_events,
                              color: accent,
                              size: size * 1.1,
                            )
                          : Text('${standing.place}', style: strong),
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
                    '${standing.hits}',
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
