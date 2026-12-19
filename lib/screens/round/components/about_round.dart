import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';

void showAboutRound(BuildContext context) {
  bottomSheetScrollcontrolled(
    context: context,
    header: 'About Round',
    height: 0.9,
    content: [
      AppText.body('What is Round?', fontWeight: FontWeight.bold),
      AppText.bodySmall(
        'Round lets you record your putts during a full round - hole by hole.\n'
        'Quickly enter distance, what the putt was for (birdie/par/bogey) and - if you want - more details.',
      ),
      const VerticalGap.small(),
      AppText.body('Scorecard & sharing', fontWeight: FontWeight.bold),
      AppText.bodySmall(
        'Open the scorecard at any time to view stats and details.\n\n'
        'For finished rounds you\'ll see a share button that opens the share sheet. The cards show display name, PDGA number and country.',
      ),
      const VerticalGap.small(),
      AppText.body('Putt details you can log', fontWeight: FontWeight.bold),
      AppText.bodySmall(
        '• Hit and miss point in the basket (grid aligned to basket edges).\n'
        '• Aim point.\n'
        '• Stance and style (can be set as default in Settings).\n'
        '• Wind direction.\n'
        '• Elevation: raised basket.\n'
        '• Death putt.\n'
        '• Uneven footing',
      ),
      const VerticalGap.small(),
      AppText.body('Stats & feedback', fontWeight: FontWeight.bold),
      AppText.bodySmall(
        'You get C1x and C2 make percentages, Putt Score, and concise, targeted feedback.\n'
        'Feedback compares your average hit point to your aim point and suggests simple, actionable tips and dgputt drills.',
      ),
      const VerticalGap.small(),
      AppText.body('Courses', fontWeight: FontWeight.bold),
      AppText.bodySmall(
        'Pick a course from the list or create a new one if it\'s missing. You can enter par and number of baskets.',
      ),
      const VerticalGap.small(),
      AppText.body('Round types', fontWeight: FontWeight.bold),
      AppText.bodySmall(
        'Choose between built‑in types (e.g., PDGA, nonPDGA, weekly) or create your own for local needs.',
      ),
    ],
  );
}

class AboutRound extends StatelessWidget {
  const AboutRound({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: () => showAboutRound(context),
      icon: const Icon(Icons.info_outline),
    );
  }
}
