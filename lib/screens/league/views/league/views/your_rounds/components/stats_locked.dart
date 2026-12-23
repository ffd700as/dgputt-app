import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/screens/paywall/subscribe_body.dart';
import 'package:material_ui/material_ui.dart';

/// Stands in for everything below the boxes on the Stats tab when the user has
/// no subscription.
class StatsLocked extends StatelessWidget {
  const StatsLocked({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: context.appDimensions.paddingCard,
        child: Column(
          children: [
            Icon(Icons.lock_outline, color: context.appColors.textMuted),
            const VerticalGap.small(),
            AppText.heading2('See all your stats', textAlign: TextAlign.center),
            const VerticalGap.small(),
            AppText.body(
              'Subscribe to see how you putt from each distance, follow your '
              'progress and compare yourself with other players.',
              textAlign: TextAlign.center,
            ),
            const VerticalGap.medium(),
            const SubscribeBody(onlyButton: true),
          ],
        ),
      ),
    );
  }
}
