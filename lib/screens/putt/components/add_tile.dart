import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:material_ui/material_ui.dart';

/// An empty place on the practice page: something can be added here.
class AddTile extends StatelessWidget {
  const AddTile({
    super.key,
    required this.label,
    required this.onTap,
    this.locked = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final radius = BorderRadius.circular(context.appDimensions.radiusCard);
    return Card(
      elevation: 0,
      color: colors.background,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: colors.textMuted),
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(context.appSpacing.verticalSm),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    locked ? Icons.lock : Icons.add,
                    color: colors.textPrimary,
                    size: 30,
                  ),
                  const VerticalGap.tiny(),
                  AppText.body(label, fontWeight: FontWeight.bold),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
