import 'package:dgputt/screens/admin/head2head/chat/chat.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/app_text.dart';

class HeadToHead extends StatefulWidget {
  const HeadToHead({super.key});

  @override
  State<HeadToHead> createState() => _HeadToHeadState();
}

class _HeadToHeadState extends State<HeadToHead> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.indigo,
      appBar: AppBar(
        title: AppText.body('Head2Head', context: context),
        actions: [
          IconButton(
            onPressed: () {
              showModalBottomSheet(
                context: context,
                builder: (_) => const Chat(),
              );
            },
            icon: Icon(Icons.chat, color: context.appColors.surface),
          ),
        ],
      ),
      body: Container(),
    );
  }
}
