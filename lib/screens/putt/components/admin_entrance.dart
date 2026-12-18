import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:material_ui/material_ui.dart';

class AdminEntrance extends StatelessWidget {
  const AdminEntrance({
    super.key,
    required this.uid,
    required this.press,
    required this.icon,
  });

  final String uid;
  final Function press;
  final IconData icon;

  static bool hasAccess(String uid) {
    return uid == 'CsR7LiGsnLWpkvMiIsz5vw5Sjvp2' ||
        uid == 'LvbYJaD4w3Uu3hCkfDQSQMvhdcA3' ||
        uid == 'ljCz9c5cNZRo2uIW204dMVBiPIO2' ||
        uid == 'oKaioZLVDrbwhgvEklnofDoSFPC3' ||
        uid == '2D2S7JrrhrVro16Rs2pIkGP5H8G3';
  }

  @override
  Widget build(BuildContext context) {
    return hasAccess(uid)
        ? IconButton(
            icon: Icon(icon, color: context.appColors.textPrimary),
            onPressed: () {
              press();
            },
            tooltip: 'Admin',
          )
        : const SizedBox.shrink();
  }
}
