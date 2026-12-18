import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_text.dart';

class ListHeader extends StatelessWidget {
  final String? text;

  const ListHeader({super.key, this.text});

  @override
  Widget build(BuildContext context) {
    return AppText.body(text!, fontWeight: FontWeight.bold);
  }
}
