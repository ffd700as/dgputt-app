import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/screens/more/components/list_header.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';

class InfoHeader extends StatelessWidget {
  final String text, dialogContent;
  final MainAxisAlignment? mainAxisAlignment;
  const InfoHeader({
    super.key,
    required this.text,
    required this.dialogContent,
    this.mainAxisAlignment,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: mainAxisAlignment ?? MainAxisAlignment.start,
      children: [
        ListHeader(text: text),
        const HorizontalGap.tiny(),
        InkWell(
          onTap: () {
            showDialog(
              context: context,
              builder: (ctx) => AlertDialog(
                title: Text(text),
                content: Text(dialogContent),
                actions: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppButton.ghost(
                        onPressed: () => Navigator.of(ctx).pop(),
                        label: 'Close',
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
          child: const Icon(Icons.info_outline),
        ),
      ],
    );
  }
}
