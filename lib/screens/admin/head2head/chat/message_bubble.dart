import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class MessageBubble extends StatelessWidget {
  final String? message;
  final bool? isMe;
  final String? displayName;
  final String? dateTime;

  const MessageBubble({
    super.key,
    this.message,
    this.isMe,
    this.displayName,
    this.dateTime,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisAlignment: isMe!
          ? MainAxisAlignment.end
          : MainAxisAlignment.start,
      children: [
        !isMe!
            ? Container(
                width: 40,
                margin: const EdgeInsets.symmetric(vertical: 4),
                child: AppText.label(displayName!),
              )
            : Container(),
        Container(
          decoration: BoxDecoration(
            color: isMe! ? Colors.indigo : Colors.grey[300],
            borderRadius: BorderRadius.only(
              topRight: const Radius.circular(12),
              topLeft: const Radius.circular(12),
              bottomLeft: Radius.circular(isMe! ? 12 : 0),
              bottomRight: Radius.circular(!isMe! ? 12 : 0),
            ),
          ),
          width: context.appView.logicalWidth * 0.4,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Column(
            crossAxisAlignment: isMe!
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            children: [
              Text(
                message!,
                style: isMe!
                    ? context.appText.bodySmall.copyWith(
                        color: context.appColors.onSecondary,
                      )
                    : context.appText.bodySmall,
              ),
              Text(
                dateTime!,
                style: isMe!
                    ? context.appText.label
                          .copyWith(color: context.appColors.onSecondary)
                          .copyWith(fontSize: 6)
                    : context.appText.label.copyWith(fontSize: 6),
              ),
            ],
          ),
        ),
        isMe!
            ? Container(
                width: 40,
                margin: const EdgeInsets.symmetric(vertical: 4),
                child: AppText.label(displayName!),
              )
            : Container(),
      ],
    );
  }
}
