import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/services/putting_lab/distance_advice.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Which distance shows a difference best, and why.
class DistanceAdviceRow extends StatelessWidget {
  const DistanceAdviceRow({
    super.key,
    required this.advice,
    required this.isChosen,
    required this.winner,
    this.showInfo = false,
  });

  final DistanceAdvice advice;

  /// Whether the player putts from there.
  final bool isChosen;

  /// What is to be found, like 'a better putter'.
  final String winner;

  /// Shows a button that explains which hit rate is best.
  final bool showInfo;

  @override
  Widget build(BuildContext context) {
    final String distance = context.watch<SettingsProvider>().dst[advice.best];
    final double? rate = advice.usualRate(advice.best);
    final String reason = rate != null
        ? 'You hit ${(100 * rate).round()}% there, so $winner shows quickest.'
        : advice.knowsPlayer
        ? 'Judging by your other putts, $winner shows quickest there.'
        : 'For most players $winner shows quickest there.';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.my_location,
          size: 16,
          color: isChosen
              ? context.appColors.success
              : context.appColors.textMuted,
        ),
        const HorizontalGap.small(),
        Expanded(child: AppText.bodySmall('Recommended: $distance. $reason')),
        if (showInfo)
          IconButton(
            icon: Icon(
              Icons.info_outline,
              size: 20,
              color: context.appColors.textMuted,
            ),
            tooltip: 'The best hit rate for a clear answer',
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => const _BestRateDialog(),
            ),
          ),
      ],
    );
  }
}

class _BestRateDialog extends StatelessWidget {
  const _BestRateDialog();

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: AppText.heading2('Which distance is best?'),
    scrollable: true,
    content: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        AppText.body(
          'Putt from where you hit about '
          '${(100 * DistanceAdvice.bestRate).round()}%, or 2 of 3.',
          fontWeight: FontWeight.bold,
        ),
        for (final (String rate, String why) in const [
          (
            'Over 90%: too close',
            'Nearly everything goes in, so both options look equally good.',
          ),
          (
            '50 to 80%: just right',
            'There is room to hit more and to miss more, so the better option '
                'shows with the fewest putts.',
          ),
          (
            'Under 30%: too far',
            'You mostly miss with both, and a few lucky hits can decide.',
          ),
        ]) ...[
          const VerticalGap.medium(),
          AppText.bodySmall(rate, fontWeight: FontWeight.bold),
          AppText.bodySmall(why),
        ],
        const VerticalGap.medium(),
        AppText.bodySmall(
          'You can still putt from any distance. The answer is only about the '
          'ones you pick.',
        ),
      ],
    ),
    actions: [
      AppButton.text(label: 'Close', onPressed: () => Navigator.pop(context)),
    ],
  );
}
