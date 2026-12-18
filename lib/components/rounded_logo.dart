import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class RoundedLogo extends StatelessWidget {
  final double? radius;
  const RoundedLogo({super.key, this.radius});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: CircleAvatar(
        backgroundColor: context.appColors.primary,
        backgroundImage: const ExactAssetImage('assets/images/dgp_logo.png'),
        radius: radius,
      ),
    );
  }
}
