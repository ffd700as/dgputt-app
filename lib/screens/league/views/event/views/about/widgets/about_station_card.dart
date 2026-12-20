import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/services/league/event_about_service.dart';
import 'package:material_ui/material_ui.dart';

/// One station in the About page: distance, putts, points, any bonuses
/// and the admin's description.
class AboutStationCard extends StatelessWidget {
  const AboutStationCard({super.key, required this.station});

  final EventAboutStation station;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final dims = context.appDimensions;
    final List<String> facts = <String>[
      if (station.distance != null) station.distance!,
      '${station.putts} ${station.putts == 1 ? 'putt' : 'putts'}',
      '${station.pointsPerHit} '
          '${station.pointsPerHit == 1 ? 'point' : 'points'} per make',
    ];

    return Container(
      width: double.infinity,
      padding: dims.paddingSmall,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(dims.radiusSmall),
        border: Border.all(color: colors.surfaceMutedStrong),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppText.bodySmall(
            station.title,
            fontWeight: FontWeight.bold,
            color: colors.ctaPrimary,
          ),
          const HorizontalGap.small(),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText.bodySmall(facts.join(' · ')),
                for (final String d in station.details) ...[
                  const VerticalGap.tiny(),
                  AppText.label(d, color: colors.textMuted),
                ],
                if (station.description != null) ...[
                  const VerticalGap.small(),
                  AppText.bodySmall(station.description!),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
