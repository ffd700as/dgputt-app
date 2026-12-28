import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/utils/launch_url.dart';
import 'package:material_ui/material_ui.dart';

/// A player's PDGA number, opening their page on pdga.com.
class PdgaNumberLink extends StatelessWidget {
  const PdgaNumberLink({super.key, required this.pdgaNumber});

  final String pdgaNumber;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => openUrl('https://www.pdga.com/player/$pdgaNumber'),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(50),
          gradient: LinearGradient(
            colors: [context.appColors.info, context.appColors.success],
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppText.bodySmall(
              '#$pdgaNumber',
              fontWeight: FontWeight.bold,
              color: context.appColors.onSecondary,
            ),
            const HorizontalGap.tiny(),
            Icon(Icons.open_in_new, size: 12, color: context.appColors.surface),
          ],
        ),
      ),
    );
  }
}
