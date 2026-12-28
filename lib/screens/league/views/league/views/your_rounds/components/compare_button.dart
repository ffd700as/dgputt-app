import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:material_ui/material_ui.dart';

/// Shows what the stats are compared with, and opens the list to change it.
class CompareButton extends StatelessWidget {
  const CompareButton({super.key, required this.label, required this.onTap});

  /// Null when nothing is compared.
  final String? label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final BorderRadius radius = BorderRadius.circular(
      context.appDimensions.radiusButton,
    );
    final String label = this.label ?? 'No one';
    return Semantics(
      button: true,
      label: 'Compare with: $label',
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Ink(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: radius,
            border: Border.all(
              color: colors.textPrimary.withValues(alpha: 0.12),
            ),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: kMinInteractiveDimension,
            ),
            child: Padding(
              padding: context.appDimensions.paddingButtonTextCompact,
              child: Row(
                children: [
                  const HorizontalGap.tiny(),
                  Icon(Icons.compare_arrows, size: 20, color: colors.info),
                  const HorizontalGap.small(),
                  AppText.bodySmall(
                    'Compare with',
                    color: colors.textPrimary.withValues(alpha: 0.7),
                  ),
                  const HorizontalGap.small(),
                  Expanded(
                    child: AppText.bodySmall(
                      label,
                      fontWeight: FontWeight.w600,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Icon(Icons.expand_more, size: 20, color: colors.textPrimary),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
