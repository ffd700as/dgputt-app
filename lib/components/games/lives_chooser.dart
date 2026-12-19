import 'package:material_ui/material_ui.dart';
import 'package:dgputt/constants/constants.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

/// Lets the user pick Classic (2 or 3 hearts) or Rienk (2, 4 or 6 discs).
class LivesChooser extends StatelessWidget {
  final void Function(int lives, bool isRinek) onSelected;

  const LivesChooser({super.key, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Classic survival
        AppText.heading2('Classic survival'),
        const VerticalGap.medium(),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [2, 3].map((count) {
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0),
              child: OutlinedButton(
                onPressed: () => onSelected(count, false),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: kVentureC),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppText.heading2('$count'),
                    const HorizontalGap.tiny(),
                    Icon(
                      Icons.favorite,
                      size: 24,
                      color: context.appColors.error,
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
        const VerticalGap.large(),
        // Rienk mode
        AppText.heading2('Rienk mode'),
        const VerticalGap.medium(),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [2, 4, 6].map((count) {
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8.0),
              child: OutlinedButton(
                onPressed: () => onSelected(count, true),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: kVentureC),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppText.heading2('$count'),
                    const HorizontalGap.tiny(),
                    Icon(
                      Icons.circle,
                      size: 24,
                      color: context.appColors.warning,
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
        const VerticalGap.xLarge(),
        const VerticalGap.custom(50),
      ],
    );
  }
}
