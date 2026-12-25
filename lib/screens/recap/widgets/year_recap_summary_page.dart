import 'package:dgputt/components/games/share/recap_parts.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/entitlement.dart';
import 'package:dgputt/models/recap.dart';
import 'package:dgputt/providers/revenuecat_provider.dart';
import 'package:dgputt/screens/paywall/subscribe_body.dart';
import 'package:dgputt/screens/recap/widgets/year_recap_overview_page.dart';
import 'package:dgputt/screens/recap/widgets/year_recap_parts.dart';
import 'package:dgputt/utils/recap_format.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The last page: the year in a few lines, to share.
class YearRecapSummaryPage extends StatelessWidget {
  const YearRecapSummaryPage({
    super.key,
    required this.recap,
    required this.onShare,
  });

  final Recap recap;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final entitlement = context.watch<RevenueCatProvider>().entitlement;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: RecapTitlePill(
              recap: recap,
              scale: YearRecapOverviewPage.scale,
            ),
          ),
        ),
        const VerticalGap.large(),
        YearRecapPanel(
          child: Column(
            children: [
              _line('Putts', recapNumber(recap.putts)),
              for (final highlight in recap.yearHighlights)
                _line(highlight.label, highlight.value, gain: highlight.gain),
            ],
          ),
        ),
        const VerticalGap.large(),
        AppButton.primary(
          label: 'Share my ${recap.periodName}',
          icon: Icons.ios_share,
          onPressed: onShare,
        ),
        if (entitlement != Entitlement.fullAccess) ...[
          const VerticalGap.large(),
          AppText.body(
            'Unlock the full picture - every distance, every month, and how '
            'your putting is trending.',
            textAlign: TextAlign.center,
          ),
          const VerticalGap.medium(),
          const SubscribeBody(onlyButton: true),
        ],
      ],
    );
  }

  Widget _line(String label, String value, {double? gain}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Expanded(child: AppText.body(label)),
        AppText.heading2(value),
        if (gain != null) ...[
          const HorizontalGap.small(),
          ?RecapChange.forHitPct(gain),
        ],
      ],
    ),
  );
}
