import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:material_ui/material_ui.dart';

class BracketMatchCard extends StatelessWidget {
  const BracketMatchCard({
    super.key,
    required this.matchLabel,
    required this.playerA,
    required this.playerB,
    required this.status,
    required this.scoreA,
    required this.scoreB,
    this.onEdit,
  });

  final String matchLabel;
  final String playerA;
  final String playerB;
  final String status;
  final int? scoreA;
  final int? scoreB;
  final VoidCallback? onEdit;

  Color _statusColor(BuildContext context) {
    switch (status.toLowerCase()) {
      case 'done':
        return context.appColors.success;
      case 'bye':
        return context.appColors.secondary;
      case 'walkover':
        return context.appColors.warning;
      default:
        return context.appColors.textMuted;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: context.appColors.surfaceMuted,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText.bodySmall(matchLabel, fontWeight: FontWeight.bold),
                AppText.body('$playerA vs $playerB'),
                AppText.bodySmall('Score: ${scoreA ?? '-'} - ${scoreB ?? '-'}'),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: _statusColor(context).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: AppText.bodySmall(
              status.toUpperCase(),
              color: _statusColor(context),
              fontWeight: FontWeight.bold,
            ),
          ),
          if (onEdit != null) ...[
            const HorizontalGap.small(),
            IconButton(
              icon: const Icon(Icons.edit, size: 18),
              onPressed: onEdit,
              tooltip: 'Edit score',
            ),
          ],
        ],
      ),
    );
  }
}
