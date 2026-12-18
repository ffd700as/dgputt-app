import 'package:dgputt/screens/more/components/list_header.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:material_ui/material_ui.dart';

class PlayedLeagues extends StatelessWidget {
  const PlayedLeagues({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: context.appColors.successMutedStrong,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ListHeader(text: 'Leagues You\'ve Played In'),
          AppText.bodySmall(
            "This section is in the works 🛠️\nComing soon!",
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
