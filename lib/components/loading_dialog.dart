import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';

dynamic showLoadingDialog({
  required BuildContext context,
  required String title,
  required Color spinnerColor,
}) {
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (BuildContext context) {
      return Dialog(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              AppText.body(
                title,
                textAlign: TextAlign.center,
                fontWeight: FontWeight.bold,
              ),
              const VerticalGap.small(),
              CupertinoActivityIndicator(color: spinnerColor, radius: 22),
            ],
          ),
        ),
      );
    },
  );
}
