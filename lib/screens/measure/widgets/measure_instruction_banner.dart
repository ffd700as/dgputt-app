import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/screens/measure/widgets/measure_overlay_card.dart';
import 'package:material_ui/material_ui.dart';

/// Translucent instruction card over the camera view: a bold lead line,
/// supporting copy, and optional status/guidance lines.
class MeasureInstructionBanner extends StatelessWidget {
  const MeasureInstructionBanner({
    super.key,
    required this.title,
    required this.message,
    this.status,
    this.statusColor,
  });

  final String title;
  final String message;

  /// Optional live status line (e.g. tracking quality) in [statusColor].
  final String? status;
  final Color? statusColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return MeasureOverlayCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          AppText.body(title, context: context, fontWeight: FontWeight.bold),
          const VerticalGap.tiny(),
          AppText.body(message, context: context),
          if (status != null) ...[
            const VerticalGap.small(),
            AppText.bodySmall(
              status!,
              context: context,
              color: statusColor,
              fontWeight: FontWeight.w600,
            ),
          ],
          const VerticalGap.small(),
          AppText.bodySmall(
            'Keep the basket and ground in view for best accuracy.',
            context: context,
            color: colors.textMuted,
          ),
        ],
      ),
    );
  }
}
