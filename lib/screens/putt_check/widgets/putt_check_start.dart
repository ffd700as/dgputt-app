import 'package:dgputt/components/games/distance_chooser.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/putt_check.dart';
import 'package:dgputt/providers/putt_check_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/putt_check/widgets/putt_check_result.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Pick a distance for a new putt check, or open an earlier one.
class PuttCheckStart extends StatelessWidget {
  const PuttCheckStart({super.key});

  @override
  Widget build(BuildContext context) {
    final check = context.watch<PuttCheckProvider>();
    final distances = context.watch<SettingsProvider>().dst;
    return ListView(
      padding: EdgeInsets.symmetric(
        vertical: context.appDimensions.paddingPage.vertical / 2,
      ),
      children: [
        Padding(
          padding: EdgeInsets.symmetric(
            horizontal: context.appDimensions.paddingPage.horizontal / 2,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText.heading2('Choose distance', context: context),
              const VerticalGap.tiny(),
              AppText.body(
                '${PuttCheckSession.length} putts. Keep the TechDisc app '
                'running in the background, connected to your disc.',
                context: context,
              ),
            ],
          ),
        ),
        const VerticalGap.medium(),
        DistanceChooser(
          dst: distances,
          range: false,
          crossAxisCount: 3,
          itemCount: distances.length,
          press: check.start,
        ),
        if (check.history.isNotEmpty) ...[
          const VerticalGap.large(),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: context.appDimensions.paddingPage.horizontal / 2,
            ),
            child: AppText.heading2('Earlier putt checks', context: context),
          ),
          for (final session in check.history)
            ListTile(
              title: AppText.body(
                '${distances[session.distanceIndex]}: ${session.makes} of '
                '${session.putts.length} made',
                context: context,
              ),
              subtitle: AppText.bodySmall(
                DateFormat.yMMMd().add_Hm().format(session.date),
                context: context,
                color: context.appColors.textMuted,
              ),
              trailing: Icon(
                Icons.chevron_right,
                color: context.appColors.textMuted,
              ),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => PuttCheckSessionScreen(session: session),
                ),
              ),
            ),
        ],
      ],
    );
  }
}
