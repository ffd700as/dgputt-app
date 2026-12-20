import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/screens/league/views/event/views/about/widgets/about_item_row.dart';
import 'package:dgputt/screens/league/views/event/views/register_score/components/station_drawing.dart';
import 'package:dgputt/screens/league/views/event/views/register_score/components/station_infographic.dart';
import 'package:dgputt/services/league/event_about_service.dart';
import 'package:dgputt/services/league/stations/station_guide_service.dart';
import 'package:material_ui/material_ui.dart';

/// The "i" in score entry: opens a guide to the station on screen, with
/// its drawing, the putts and what they are worth, the admin's description
/// and how the round works.
class StationInfoButton extends StatelessWidget {
  const StationInfoButton({
    super.key,
    required this.format,
    required this.stations,
    required this.sequence,
    required this.standardDistances,
    this.tieBreak = false,
  });

  final FormatConfig format;

  /// Stations being played (0 = S1): the page's, or in a Gauntlet or Score
  /// by makes those of the group's players. Empty guides to every station.
  final List<int> stations;

  /// Page being played, from 0.
  final int sequence;

  /// The viewer's distance list in their unit setting.
  final List<String> standardDistances;
  final bool tieBreak;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Station info',
      visualDensity: VisualDensity.compact,
      icon: Icon(Icons.info_outline, color: context.appColors.textPrimary),
      onPressed: () => _open(context),
    );
  }

  void _open(BuildContext context) {
    const StationGuideService service = StationGuideService();
    final bool one = stations.length == 1;
    final List<StationGuide> guides = <StationGuide>[
      for (int i = 0; i < format.stations.length; i++)
        if (stations.isEmpty || stations.contains(i))
          service.guide(
            format,
            i,
            standardDistances,
            sequence: sequence,
            tieBreak: tieBreak,
          ),
    ];
    // The round's own rules don't apply in a tie-break.
    final WinConditionSign? sign = tieBreak
        ? null
        : service.winConditionSign(format);
    final Widget? round = tieBreak
        ? null
        : _InfoCard(
            title: 'How the round works',
            children: [
              AppText.bodySmall(
                EventAboutService.winConditionDescription(
                  format,
                  // Only when a station shown here has escalating points.
                  escalating:
                      <int>[
                        for (int i = 0; i < format.stations.length; i++)
                          if (stations.isEmpty || stations.contains(i)) i,
                      ].any(
                        (int i) =>
                            format.stations[i].points.scoring ==
                            StationScoring.escalating,
                      ),
                ),
              ),
            ],
          );
    bottomSheetScrollcontrolled(
      context: context,
      header: 'Station info',
      height: 0.75,
      content: [
        // Several stations: which one is yours comes from the round's rules.
        if (!one && round != null) ...[round, const VerticalGap.medium()],
        for (final (int i, StationGuide g) in guides.indexed) ...[
          // Once is enough when there are several drawings.
          _GuideCard(guide: g, sign: i == 0 ? sign : null),
          const VerticalGap.medium(),
        ],
        if (one && round != null) round,
      ],
    );
  }
}

class _GuideCard extends StatelessWidget {
  const _GuideCard({required this.guide, this.sign});

  final StationGuide guide;
  final WinConditionSign? sign;

  @override
  Widget build(BuildContext context) {
    return _InfoCard(
      title: guide.title,
      children: [
        StationDrawing(
          distance: guide.distance,
          elevatedBasket: guide.elevatedBasket,
          ground: guide.ground,
          obstacle: guide.obstacle,
          sign: sign,
        ),
        const VerticalGap.medium(),
        StationInfographic(guide: guide),
        if (guide.description != null) ...[
          const VerticalGap.medium(),
          AppText.body(guide.description!),
        ],
        for (final EventAboutItem item in guide.items) ...[
          const VerticalGap.small(),
          AboutItemRow(item: item),
        ],
      ],
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final dims = context.appDimensions;
    return Container(
      width: double.infinity,
      padding: dims.paddingCard,
      decoration: BoxDecoration(
        color: colors.surfaceMuted,
        borderRadius: BorderRadius.circular(dims.radiusCard),
        border: Border.all(color: colors.surfaceMutedStrong),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppText.heading2(title),
          const VerticalGap.small(),
          ...children,
        ],
      ),
    );
  }
}
