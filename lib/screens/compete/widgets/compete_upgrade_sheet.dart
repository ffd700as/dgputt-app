import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/screens/paywall/subscribe_body.dart';
import 'package:material_ui/material_ui.dart';

void showCompeteUpgradeSheet(
  BuildContext context, {
  required String modeLabel,
}) {
  bottomSheetScrollcontrolled(
    context: context,
    height: 0.7,
    header: 'Upgrade to Create',
    content: [
      AppText.body(
        'Free users can join leagues, events, and matches. Upgrade to create $modeLabel.',
        textAlign: TextAlign.center,
      ),
      const VerticalGap.medium(),
      const SubscribeBody(onlyButton: true),
      const VerticalGap.small(),
      AppButton.text(
        label: 'Not now',
        onPressed: () => Navigator.of(context).pop(),
      ),
    ],
  );
}
