import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_text.dart';

class TdToolsEventAction extends StatelessWidget {
  final Function onTap;
  final IconData icon;
  final String label;

  const TdToolsEventAction({
    super.key,
    required this.onTap,
    required this.icon,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 72,
      child: InkWell(
        onTap: () {
          onTap();
        },
        child: Column(
          children: [
            Icon(icon),
            AppText.label(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
