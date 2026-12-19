import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

dynamic bottomSheetScrollcontrolled({
  required BuildContext context,
  List<Widget>? content,
  double? height,
  Function? onClose,
  required String header,
}) {
  return showModalBottomSheet(
    isScrollControlled: true,
    context: context,
    builder: (context) => Scaffold(
      backgroundColor: Colors.transparent,
      body: DraggableScrollableSheet(
        initialChildSize: height!,
        // Capped to the requested height rather than the 1.0 default: without
        // this, scrolling to the bottom of a long list (once the list itself
        // has nowhere left to scroll) grows the sheet the rest of the way to
        // fill the screen, dragging the header and close button up past the
        // status bar where they can no longer be tapped.
        maxChildSize: height,
        // A Material rather than a decorated Container: ListTile and friends
        // paint their background and ink on the nearest Material ancestor, so
        // a coloured box in between would hide those effects (and trips the
        // framework's "ink splashes may be invisible" assertion).
        builder: (_, controller) => Material(
          color: context.appColors.background,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 40.0),
                  // Drive the ListView with the sheet's own drag controller so
                  // dragging the sheet scrolls its content (and vice-versa),
                  // instead of the two fighting each other.
                  child: ListView(
                    controller: controller,
                    // Multiline fields keep Enter for new lines, so a drag
                    // is one of the ways to put the keyboard away.
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    children: content!,
                  ),
                ),
                Positioned(
                  top: 0,
                  right: 0,
                  child: IconButton(
                    onPressed: () {
                      onClose?.call();
                      Navigator.of(context).pop();
                    },
                    icon: const Icon(Icons.close_outlined),
                  ),
                ),
                Positioned(top: 0, child: AppText.heading2(header)),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
