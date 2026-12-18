import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';

void showRoundTour(BuildContext context) {
  bottomSheetScrollcontrolled(
    context: context,
    header: 'Round Tour',
    height: 0.9,
    content: [
      AppText.body('Welcome to Round in dgputt!', fontWeight: FontWeight.bold),
      AppText.bodySmall('Follow these quick steps to start your first round.'),
      const VerticalGap.medium(),
      AppText.body('1. Start a new round', fontWeight: FontWeight.bold),
      AppText.bodySmall(
        'Choose a round type and select the course you\'re playing - or create it if it\'s not in the app.'
        '\n\n'
        'You can also create custom round types from the menu. Perfect for local weeklies.',
      ),
      const VerticalGap.small(),
      AppText.body('2. Register your putts', fontWeight: FontWeight.bold),
      AppText.bodySmall(
        'Log putts hole by hole. Distance and what the putt was for (birdie/par/bogey) are required.'
        '\n\n'
        'Add details when you want: hit/miss point, stance, wind, elevation and more.'
        '\n\n'
        'Set default stance and style in Settings to save taps.',
      ),
      const VerticalGap.small(),
      AppText.body('3. View your stats', fontWeight: FontWeight.bold),
      AppText.bodySmall(
        'Open the scorecard anytime to see round stats.'
        '\n\n'
        'You\'ll get detailed putting stats, plus a scoresheet with per‑hole and total score.',
      ),
      const VerticalGap.small(),
      AppText.body('4. View your progress', fontWeight: FontWeight.bold),
      AppText.bodySmall(
        'After a few rounds, check Progress to track trends over time.'
        '\n\n'
        'Compare rounds, see long‑term putting stats and revisit your best putts.',
      ),
    ],
  );
}
