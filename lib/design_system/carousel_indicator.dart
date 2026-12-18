import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:material_ui/material_ui.dart';

/// Row of dots showing the position within an auto-advancing carousel.
class CarouselIndicator extends StatelessWidget {
  const CarouselIndicator({
    super.key,
    required this.count,
    required this.activeIndex,
    this.activeColor,
    this.inactiveColor,
  });

  final int count;
  final int activeIndex;

  /// Dot colours; default to the carousel look (CTA over a muted dot).
  /// Pass your own on a plain surface, where the default muted dot is
  /// nearly invisible in light mode.
  final Color? activeColor;
  final Color? inactiveColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List<Widget>.generate(count, (index) {
        final bool isActive = index == activeIndex;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          margin: const EdgeInsets.symmetric(horizontal: 3),
          width: isActive ? 16 : 6,
          height: 6,
          decoration: BoxDecoration(
            color: isActive
                ? (activeColor ?? colors.ctaPrimary)
                : (inactiveColor ?? colors.surfaceMutedStrong),
            borderRadius: BorderRadius.circular(3),
          ),
        );
      }),
    );
  }
}
