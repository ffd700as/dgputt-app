import 'package:material_ui/material_ui.dart';

dynamic showDefaultDialog({
  required BuildContext context,
  String? title,
  Widget? content,
  List<Widget>? actions,
}) {
  showDialog(
    context: context,
    builder: (_) =>
        AlertDialog(title: Text(title!), content: content, actions: actions),
  );
}
