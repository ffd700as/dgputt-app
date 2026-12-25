import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/providers/league/active_league/your_rounds_provider.dart';
import 'package:dgputt/screens/league/views/event/components/share/league_event_share.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Every event the player has putted in, with their place and their hit
/// percentage next to the event average.
class AllEvents extends StatelessWidget {
  const AllEvents({super.key, required this.events});

  final List<PlayedEvent> events;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: ExpansionTile(
        initiallyExpanded: true,
        title: AppText.heading2('All events'),
        children: [
          for (final (int i, PlayedEvent event) in events.indexed) ...[
            if (i > 0)
              Divider(
                height: 1,
                color: context.appColors.textPrimary.withValues(alpha: 0.12),
              ),
            _EventRow(event),
          ],
        ],
      ),
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow(this.event);

  final PlayedEvent event;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final int? place = event.place;
    final DateTime? date = event.date;
    final int mine = event.hitPercent.round();
    final int average = event.averagePercent.round();
    return MergeSemantics(
      child: Padding(
        padding: context.appDimensions.paddingCard,
        child: Row(
          children: [
            SizedBox(
              width: 44,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: AppText.heading2(
                  place == null ? '-' : placeLabel(place),
                  maxLines: 1,
                ),
              ),
            ),
            const HorizontalGap.small(),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText.body(
                    event.title,
                    fontWeight: FontWeight.w600,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  AppText.bodySmall(
                    [
                      if (date != null) DateFormat('d MMM yyyy').format(date),
                      if (event.format.isNotEmpty) event.format,
                    ].join(' · '),
                    color: colors.textMuted,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const HorizontalGap.small(),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                AppText.body(
                  '$mine%',
                  fontWeight: FontWeight.bold,
                  color: mine > average ? colors.success : null,
                ),
                AppText.bodySmall('Avg $average%', color: colors.textMuted),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
