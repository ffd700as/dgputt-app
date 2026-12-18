import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class WhatNowContainer extends StatelessWidget {
  final Color bgColor;
  final String header;
  final String content;
  final String? intro;
  final String? value;

  const WhatNowContainer({
    super.key,
    required this.bgColor,
    required this.header,
    required this.content,
    this.value,
    this.intro,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      margin: const EdgeInsets.symmetric(vertical: 5),
      decoration: BoxDecoration(
        color: bgColor.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          AppText.body(header, fontWeight: FontWeight.bold),
          AppText.bodySmall(content),
          value != null
              ? RichText(
                  text: TextSpan(
                    text: '$intro',
                    style: context.appText.bodySmall,
                    children: [
                      TextSpan(
                        text: value!,
                        style: context.appText.body.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                )
              : Container(),
        ],
      ),
    );
  }
}
