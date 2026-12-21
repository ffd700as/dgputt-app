import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/services/league/event_about_service.dart';
import 'package:material_ui/material_ui.dart';

/// A label / value line, with an optional longer explanation under it.
class AboutItemRow extends StatelessWidget {
  const AboutItemRow({super.key, required this.item});

  final EventAboutItem item;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 2,
              child: AppText.bodySmall(item.label, color: colors.textMuted),
            ),
            Expanded(
              flex: 3,
              child: AppText.bodySmall(
                item.value,
                fontWeight: FontWeight.bold,
                textAlign: TextAlign.end,
              ),
            ),
          ],
        ),
        if (item.note != null) ...[
          const VerticalGap.tiny(),
          AppText.label(item.note!, color: colors.textMuted),
        ],
      ],
    );
  }
}
