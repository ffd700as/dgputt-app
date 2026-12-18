import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class FormElementContainer extends StatelessWidget {
  final Widget child;
  final Alignment alignment;

  const FormElementContainer({
    super.key,
    required this.child,
    required this.alignment,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 50,
      width: double.infinity,
      alignment: alignment,
      decoration: BoxDecoration(
        color: context.appColors.surface,
        border: Border.all(color: context.appColors.textMuted, width: .5),
        borderRadius: BorderRadius.circular(8),
      ),
      child: child,
    );
  }
}
