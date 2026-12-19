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
                // Scroll-controlled and padded by the keyboard height so the
                // message field stays above the keyboard.
                isScrollControlled: true,
                useSafeArea: true,
                builder: (sheetContext) => Padding(
                  padding: EdgeInsets.only(
                    bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
                  ),
                  child: const Chat(),
                ),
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
