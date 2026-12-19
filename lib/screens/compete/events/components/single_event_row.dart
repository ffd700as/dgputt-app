import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/models/single_event_models.dart';
import 'package:dgputt/screens/compete/events/components/event_meta.dart';
import 'package:dgputt/screens/compete/events/components/single_event_actions.dart';
import 'package:dgputt/screens/compete/events/components/single_event_navigation.dart';
import 'package:dgputt/services/league/league_next_event_service.dart';
import 'package:material_ui/material_ui.dart';

/// Visual treatment of a [SingleEventRow].
enum SingleEventRowStyle {
  /// Default card on the page background.
  plain,

  /// Followed events: tinted with the primary colour and a coloured edge.
  followed,

  /// Featured events: tinted with the call-to-action blue.
  featured,
}

/// Compact event row: date block, title, time/location and mode chip.
class SingleEventRow extends StatefulWidget {
  const SingleEventRow({
    super.key,
    required this.event,
    this.style = SingleEventRowStyle.plain,
    this.overline,
    this.showActions = true,
    this.onTap,
    this.trailing,
    this.distanceMeters,
  });

  final SingleEventInstance event;
  final SingleEventRowStyle style;

  /// How far the event's venue is from the player, when that is known and
  /// worth showing.
  ///
  /// Passed in rather than read from `SingleEventsProvider`, so this row can
  /// be used outside the events directory - the leagues page shows league
  /// events with it - without dragging that provider along for a distance
  /// those pages never have.
  final double? distanceMeters;

  /// Small muted label above the title, used where the event's context is not
  /// obvious from the surrounding page (e.g. the league it belongs to).
  final String? overline;

  /// Whether to show the follow and feature toggles. Off for rows that are
  /// not backed by `SingleEventsProvider` favourites.
  final bool showActions;

  /// Overrides the default tap behaviour of opening the event as a single
  /// event.
  final VoidCallback? onTap;

  /// Optional action shown at the trailing edge of the row, vertically
  /// centred. Sized to fit the existing row height.
  final Widget? trailing;

  @override
  State<SingleEventRow> createState() => _SingleEventRowState();
}

class _SingleEventRowState extends State<SingleEventRow> {
  bool _descriptionExpanded = false;

  @override
  Widget build(BuildContext context) {
    final SingleEventInstance event = widget.event;
    final SingleEventRowStyle style = widget.style;
    final colors = context.appColors;
    final dimensions = context.appDimensions;
    final String detail = eventDetailLine(
      context,
      event,
      widget.distanceMeters,
    );
    final String description = event.description?.trim() ?? '';
    final bool hasDescription = description.isNotEmpty;
    final Color background = switch (style) {
      SingleEventRowStyle.plain => colors.surface,
      SingleEventRowStyle.followed => colors.primary.withValues(alpha: 0.13),
      SingleEventRowStyle.featured => colors.ctaPrimary.withValues(alpha: 0.07),
    };
    final DateTime now = DateTime.now();
    final DateTime? eventDate = event.listDate(now);
    final bool isUpcoming =
        event.finished != true &&
        eventDate != null &&
        LeagueNextEventService.isUpcoming(eventDate, now);
    final Color edge = switch (style) {
      // Upcoming events get the same yellow edge as a followed one, so
      // "this is still to come" reads the same everywhere a card shows it.
      // A past event keeps the neutral edge instead.
      SingleEventRowStyle.plain =>
        isUpcoming ? colors.primary : colors.textMuted,
      SingleEventRowStyle.followed => colors.primary,
      SingleEventRowStyle.featured => _darken(colors.ctaPrimary, 0.15),
    };

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(dimensions.radiusCard),
      ),
      child: InkWell(
        onTap: widget.onTap ?? () => openSingleEvent(context, event),
        child: Container(
          decoration: BoxDecoration(
            color: background,
            // Non-uniform border is allowed here because the rounded corners
            // are clipped by the Card, not by this decoration.
            border: Border(left: BorderSide(color: edge, width: 4)),
          ),
          padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
          child: Row(
            // Centred so the date block sits against the middle of the
            // title / detail / chips column.
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              EventDateBlock(
                date: eventDate,
                caption: !event.listsByEnd(now)
                    ? null
                    : (event.finished == true ||
                          !now.isBefore(event.parsedEndDate!))
                    ? 'ENDED'
                    : 'ENDS',
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // The trailing action sits beside the overline and title,
                    // centred across those two lines rather than the whole row.
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (widget.overline != null &&
                                  widget.overline!.trim().isNotEmpty)
                                AppText.label(
                                  widget.overline!.trim(),
                                  color: colors.textMuted,
                                  fontWeight: FontWeight.bold,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              Row(
                                children: [
                                  Expanded(
                                    child: AppText.body(
                                      event.title?.trim().isNotEmpty == true
                                          ? event.title!.trim()
                                          : 'Untitled event',
                                      fontWeight: FontWeight.bold,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (widget.showActions)
                                    SingleEventActions(event: event),
                                ],
                              ),
                            ],
                          ),
                        ),
                        if (widget.trailing != null) ...[
                          const SizedBox(width: 8),
                          widget.trailing!,
                        ],
                      ],
                    ),
                    if (detail.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      AppText.bodySmall(
                        detail,
                        color: colors.textMuted,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: 6),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              EventModeChip(event: event),
                              EventPlayerCount(
                                count: event.playerCount,
                                limit: event.limit,
                              ),
                            ],
                          ),
                        ),
                        if (hasDescription)
                          _DescriptionToggle(
                            expanded: _descriptionExpanded,
                            onTap: () => setState(
                              () =>
                                  _descriptionExpanded = !_descriptionExpanded,
                            ),
                          ),
                      ],
                    ),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeInOut,
                      alignment: Alignment.topLeft,
                      child: hasDescription && _descriptionExpanded
                          ? Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: AppText.bodySmall(
                                description,
                                color: colors.textMuted,
                              ),
                            )
                          : const SizedBox(width: double.infinity),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Color _darken(Color color, double amount) {
  final HSLColor hsl = HSLColor.fromColor(color);
  return hsl.withLightness((hsl.lightness - amount).clamp(0.0, 1.0)).toColor();
}

/// The chevron that reveals an event's description, bottom-right of the row.
/// Its own [InkWell] keeps the tap from also opening the event.
class _DescriptionToggle extends StatelessWidget {
  const _DescriptionToggle({required this.expanded, required this.onTap});

  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Icon(
          expanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
          size: 20,
          color: context.appColors.textMuted,
        ),
      ),
    );
  }
}
