import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/screens/compete/events/components/event_meta.dart';
import 'package:dgputt/screens/league/views/event/components/td_tools/round_time_label.dart';
import 'package:dgputt/services/league/league_event_td_summary_service.dart';
import 'package:material_ui/material_ui.dart';

/// Per-round and total figures for a finished event on the TD screen:
/// play time, players and putts, plus the event's format, type and rating.
class TdEventSummary extends StatelessWidget {
  const TdEventSummary({super.key, required this.value});

  final LeagueEventProvider value;

  @override
  Widget build(BuildContext context) {
    final TdEventSummaryData summary = LeagueEventTdSummaryService.build(
      format: value.eventFormat,
      type: value.eventType,
      playerMode: value.activeEvent?.playerMode ?? PlayerMode.singles,
      rated: value.activeEvent?.ratingEnabled ?? false,
      roundCount: value.rounds,
      players: value.activeEvent?.players,
      // Flex rounds have no shared clock; ignore timers older events kept.
      roundTimers: value.eventType == EventType.flex
          ? const {}
          : value.roundTimers,
      matchesPerRound: value.matchesPerRound,
    );

    final bool showTime = summary.totalPlayTime != null;
    final bool showPutts = summary.totalPutts != null;

    return Container(
      width: double.infinity,
      padding: context.appDimensions.paddingCard,
      decoration: BoxDecoration(
        color: context.appColors.surfaceMuted,
        borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppText.heading2('Summary'),
          const VerticalGap.small(),
          Wrap(
            spacing: context.appSpacing.verticalSm,
            runSpacing: context.appSpacing.verticalSm,
            children: [
              _MetaChip(label: 'Format', value: eventGameLabel(summary.format)),
              _MetaChip(
                label: 'Type',
                value: eventCompetitionLabel(summary.type, summary.playerMode),
              ),
              _MetaChip(label: 'Rated', value: summary.rated ? 'Yes' : 'No'),
            ],
          ),
          const VerticalGap.medium(),
          if (summary.rounds.isEmpty)
            AppText.body(
              'No rounds were played.',
              color: context.appColors.textMuted,
            )
          else
            _SummaryTable(
              summary: summary,
              showTime: showTime,
              showPutts: showPutts,
            ),
          if (summary.rounds.isNotEmpty && !showTime) ...[
            const VerticalGap.small(),
            AppText.bodySmall(
              'No round times are stored for this event.',
              color: context.appColors.textMuted,
            ),
          ],
          if (summary.playTimeIsPartial) ...[
            const VerticalGap.small(),
            AppText.bodySmall(
              'Total time covers ${summary.timedRounds} of '
              '${summary.rounds.length} rounds. The others have no stored time.',
              color: context.appColors.textMuted,
            ),
          ],
          if (showTime) ...[
            const VerticalGap.tiny(),
            AppText.bodySmall(
              'Time is the round clock while running. Pauses are not counted.',
              color: context.appColors.textMuted,
            ),
          ],
        ],
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: context.appDimensions.paddingSmall,
      decoration: BoxDecoration(
        color: context.appColors.surface,
        borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppText.bodySmall(label, color: context.appColors.textMuted),
          const HorizontalGap.tiny(),
          AppText.bodySmall(
            value,
            color: context.appColors.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ],
      ),
    );
  }
}

class _SummaryTable extends StatelessWidget {
  const _SummaryTable({
    required this.summary,
    required this.showTime,
    required this.showPutts,
  });

  final TdEventSummaryData summary;
  final bool showTime;
  final bool showPutts;

  @override
  Widget build(BuildContext context) {
    final Color divider = context.appColors.textMuted.withValues(alpha: 0.3);

    TableRow row(
      List<String> cells, {
      bool header = false,
      bool total = false,
    }) {
      return TableRow(
        decoration: total
            ? BoxDecoration(
                border: Border(top: BorderSide(color: divider)),
              )
            : null,
        children: [
          for (int i = 0; i < cells.length; i++)
            Padding(
              padding: context.appDimensions.paddingSmall,
              child: AppText.bodySmall(
                cells[i],
                textAlign: i == 0 ? TextAlign.start : TextAlign.end,
                color: header
                    ? context.appColors.textMuted
                    : context.appColors.textPrimary,
                fontWeight: header || total ? FontWeight.bold : null,
              ),
            ),
        ],
      );
    }

    String time(Duration? d) => d == null ? '-' : RoundTimeLabel.format(d);

    List<String> cells(
      String label,
      Duration? playTime,
      int players,
      int? putts,
    ) => [
      label,
      if (showTime) time(playTime),
      '$players',
      if (showPutts) '${putts ?? '-'}',
    ];

    return Table(
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      columnWidths: const {0: FlexColumnWidth(1.4)},
      children: [
        row([
          'Round',
          if (showTime) 'Time',
          'Players',
          if (showPutts) 'Putts',
        ], header: true),
        for (final TdRoundSummary round in summary.rounds)
          row(
            cells(
              'Round ${round.roundIndex + 1}',
              round.playTime,
              round.players,
              round.putts,
            ),
          ),
        row(
          cells(
            'Total',
            summary.totalPlayTime,
            summary.totalPlayers,
            summary.totalPutts,
          ),
          total: true,
        ),
      ],
    );
  }
}
