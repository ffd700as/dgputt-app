import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:material_ui/material_ui.dart';

/// The division a row competes in, shown under the name in every format.
class ResultsDivisionBadge extends StatelessWidget {
  const ResultsDivisionBadge({super.key, required this.division});

  final String? division;

  @override
  Widget build(BuildContext context) {
    final String code = division ?? '';
    if (code.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 2),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: context.appColors.secondary.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(50),
      ),
      child: AppText.label(
        code.toUpperCase(),
        fontWeight: FontWeight.bold,
        color: context.appColors.secondary,
      ),
    );
  }
}
