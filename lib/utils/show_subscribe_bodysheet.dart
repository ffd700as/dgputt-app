import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/screens/paywall/subscribe_body.dart';
import 'package:material_ui/material_ui.dart';

dynamic showSubscribebodySheet(BuildContext context) {
  return bottomSheetScrollcontrolled(
    context: context,
    header: "You're on the Free plan",
    height: 0.5,
    content: [
      Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
        ),
        child: const SubscribeBody(onlyButton: false),
      ),
    ],
  );
}
