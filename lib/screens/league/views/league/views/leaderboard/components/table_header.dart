import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_text.dart';

class TableHeader extends StatelessWidget {
  const TableHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: AppText.bodySmall('Pos'),
      title: AppText.bodySmall('Player'),
      trailing: SizedBox(
        width: 150,
        child: Row(
          children: [
            SizedBox(width: 50, child: AppText.bodySmall('Sum')),
            Container(
              alignment: Alignment.center,
              width: 50,
              child: AppText.bodySmall('H%'),
            ),
            Container(
              alignment: Alignment.center,
              width: 50,
              child: AppText.bodySmall('Rounds'),
            ),
          ],
        ),
      ),
    );
  }
}
