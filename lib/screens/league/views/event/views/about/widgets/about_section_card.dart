import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/screens/league/views/event/views/about/widgets/about_item_row.dart';
import 'package:dgputt/screens/league/views/event/views/about/widgets/about_station_card.dart';
import 'package:dgputt/services/league/event_about_service.dart';
import 'package:material_ui/material_ui.dart';

/// One About section: a heading, label / value lines, rule bullets and,
/// for Stations events, a card per station.
class AboutSectionCard extends StatelessWidget {
  const AboutSectionCard({super.key, required this.section});

  final EventAboutSection section;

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
          AppText.body(section.title, fontWeight: FontWeight.bold),
          for (final EventAboutItem item in section.items) ...[
            const VerticalGap.small(),
            AboutItemRow(item: item),
          ],
          if (section.bullets.isNotEmpty) const VerticalGap.small(),
          for (final String rule in section.bullets) ...[
            const VerticalGap.tiny(),
            AppText.bodySmall('• $rule'),
          ],
          for (final EventAboutStation station in section.stations) ...[
            const VerticalGap.small(),
            AboutStationCard(station: station),
          ],
        ],
      ),
    );
  }
}
