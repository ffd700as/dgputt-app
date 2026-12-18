import 'package:dgputt/components/games/summary/summary_section.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/services/data/cornhole_day_service.dart';
import 'package:material_ui/material_ui.dart';

/// One opponent's line in the day's standings.
class CornholeStandingRow {
  const CornholeStandingRow({
    required this.name,
    required this.record,
    this.current = false,
  });

  final String name;
  final CornholeDayRecord record;

  /// Whether this is the opponent just played, which the row marks so the
  /// match above can be found in the table at a glance.
  final bool current;
}

/// How today has gone against each bot.
///
/// Only worth showing once the day holds more than one match - a table of a
/// single result says nothing the card above it hasn't already said. Sits
/// above the matchup so the day frames the match rather than the other way
/// round: the standings are what a player comes back to the screen for after
/// a run of rematches.
class CornholeDayStandingsCard extends StatelessWidget {
  const CornholeDayStandingsCard({super.key, required this.rows});

  final List<CornholeStandingRow> rows;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final dimensions = context.appDimensions;
    final played = rows.where((row) => row.record.matches > 0).toList();
    final wins = played.fold(0, (total, row) => total + row.record.wins);
    final losses = played.fold(0, (total, row) => total + row.record.losses);

    return SummarySection(
      title: 'Today',
      child: Container(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(dimensions.radiusCard),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < played.length; i++) ...[
              if (i > 0) const VerticalGap.tiny(),
              _StandingRow(row: played[i]),
            ],
            const VerticalGap.tiny(),
            Divider(
              height: 8,
              color: colors.textPrimary.withValues(alpha: 0.08),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                AppText.label(
                  'ALL MATCHES',
                  context: context,
                  color: colors.textMuted,
                  fontWeight: FontWeight.bold,
                ),
                AppText.bodySmall(
                  '$wins–$losses',
                  context: context,
                  fontWeight: FontWeight.bold,
                  color: wins > losses
                      ? colors.success
                      : wins < losses
                      ? colors.warning
                      : colors.textPrimary,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StandingRow extends StatelessWidget {
  const _StandingRow({required this.row});

  final CornholeStandingRow row;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final record = row.record;
    // Green when ahead on the day, orange when behind, plain when level.
    final color = record.wins > record.losses
        ? colors.success
        : record.wins < record.losses
        ? colors.warning
        : colors.textPrimary;

    return Semantics(
      label:
          '${row.name}: ${record.wins} won, ${record.losses} lost'
          '${row.current ? ', just played' : ''}',
      child: Row(
        children: [
          if (row.current) ...[
            Icon(
              Icons.play_arrow,
              size: 12,
              color: context.gameColors.cornhole,
            ),
            const HorizontalGap.tiny(),
          ],
          Expanded(
            child: AppText.bodySmall(
              row.name,
              context: context,
              fontWeight: row.current ? FontWeight.bold : null,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const HorizontalGap.small(),
          AppText.bodySmall(
            record.score,
            context: context,
            color: color,
            fontWeight: FontWeight.bold,
          ),
        ],
      ),
    );
  }
}
