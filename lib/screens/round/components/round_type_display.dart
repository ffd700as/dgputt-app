import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class RoundTypeDisplay extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<Color> colors;

  const RoundTypeDisplay({
    super.key,
    required this.icon,
    required this.title,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 1,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          gradient: LinearGradient(
            colors: colors,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: context.appColors.surface, size: 30),
              AppText.body(
                title,
                fontWeight: FontWeight.bold,
                color: context.appColors.onSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
