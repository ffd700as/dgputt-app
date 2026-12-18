import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/screens/admin/head2head/chat/messages.dart';
import 'package:dgputt/screens/admin/head2head/chat/new_message.dart';
import 'package:material_ui/material_ui.dart';

class Chat extends StatelessWidget {
  const Chat({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.only(top: 16, left: 8, right: 8),
      height: double.infinity,
      width: double.infinity,
      decoration: BoxDecoration(
        color: context.appColors.background,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(12),
          topRight: Radius.circular(12),
        ),
      ),
      child: const Column(children: [Messages(), NewMessage()]),
    );
  }
}
