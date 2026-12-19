import 'package:material_ui/material_ui.dart';

import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

@Deprecated('Use AppButton from design_system/app_button.dart instead')
class DefaultButton extends StatelessWidget {
  final String? text;
  final VoidCallback? press;
  final Color? color;

  const DefaultButton({super.key, this.text, this.press, this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: context.appView.logicalWidth * 0.69,
      height: 40,
      child: ElevatedButton(
        style: TextButton.styleFrom(backgroundColor: color),
        onPressed: press,
        child: FittedBox(
          child: AppText.body(
            text!,
            fontWeight: FontWeight.bold,
            color: context.appColors.onSecondary,
          ),
        ),
      ),
    );
  }
}

@Deprecated('Use AppButton from design_system/app_button.dart instead')
class DefaultLoadingButton extends StatelessWidget {
  const DefaultLoadingButton({super.key, this.color});
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: context.appView.logicalWidth * 0.85,
      height: 50,
      child: ElevatedButton(
        style: TextButton.styleFrom(elevation: 5, backgroundColor: color),
        onPressed: () {},
        child: CircularProgressIndicator(color: context.appColors.onSecondary),
      ),
    );
  }
}

class ActionButton extends StatelessWidget {
  final String text;
  final void Function()? press;
  final Color color;

  const ActionButton({
    super.key,
    required this.text,
    required this.press,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2.0),
      child: TextButton(
        style: TextButton.styleFrom(
          disabledBackgroundColor: context.appColors.textPrimary.withValues(
            alpha: 0.3,
          ),
          disabledForegroundColor: context.appColors.surface,
          backgroundColor: color,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 0),
          foregroundColor: context.appColors.surface,
          animationDuration: const Duration(milliseconds: 600),
        ),
        onPressed: press,
        child: AppText.body(
          text,
          fontWeight: FontWeight.bold,
          color: context.appColors.onSecondary,
        ),
      ),
    );
  }
}
