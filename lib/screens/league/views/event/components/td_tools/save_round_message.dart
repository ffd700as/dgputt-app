import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:material_ui/material_ui.dart';

/// What the TD is told before saving a round: that it is final, and who has
/// no scores and will be marked as DNS.
class SaveRoundMessage extends StatelessWidget {
  const SaveRoundMessage({super.key, required this.namesWithoutScores});

  final List<String> namesWithoutScores;

  @override
  Widget build(BuildContext context) {
    final int count = namesWithoutScores.length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (count > 0) ...[
          AppText.body(
            count == 1
                ? '1 player has no scores and will be marked as DNS:'
                : '$count players have no scores and will be marked as DNS:',
            fontWeight: FontWeight.bold,
            color: context.appColors.error,
          ),
          const VerticalGap.small(),
          AppText.bodySmall(namesWithoutScores.join(', ')),
          const VerticalGap.medium(),
        ],
        AppText.body('Saving the scores can\'t be undone.'),
      ],
    );
  }
}
