import 'package:material_ui/material_ui.dart';

import 'basket_grid.dart';

import 'package:dgputt/design_system/app_theme_extension.dart';

/// Widget that lets the user tap anywhere on the basket image. It returns the
/// normalized tap offset (0..1 in both directions).
class BasketPointPicker extends StatelessWidget {
  final bool isHit;
  final Offset? selected;
  final ValueChanged<Offset> onSelected;
  final bool showGrid;
  final bool useIcon;
  final Offset? aimPoint;

  const BasketPointPicker({
    super.key,
    required this.isHit,
    required this.selected,
    required this.onSelected,
    this.showGrid = false,
    this.useIcon = false,
    this.aimPoint,
  });

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          const markerWidth = 64.0;
          const markerHeight = 10.0;
          Offset normalize(Offset local) {
            final raw = Offset(local.dx / w, local.dy / h);
            return Offset(raw.dx.clamp(0.0, 1.0), raw.dy.clamp(0.0, 1.0));
          }

          return GestureDetector(
            onTapDown: (details) {
              final offset = normalize(details.localPosition);
              onSelected(offset);
            },
            onPanDown: (details) {
              final offset = normalize(details.localPosition);
              onSelected(offset);
            },
            onPanUpdate: (details) {
              final offset = normalize(details.localPosition);
              onSelected(offset);
            },
            child: Stack(
              children: [
                Image.asset(
                  'assets/images/basket.png',
                  width: w,
                  height: h,
                  fit: BoxFit.cover,
                ),
                if (showGrid) BasketGrid(),
                if (aimPoint != null)
                  Positioned(
                    left: aimPoint!.dx * w - 21,
                    top: aimPoint!.dy * h - 21,
                    child: Icon(
                      Icons.center_focus_strong,
                      color: context.appColors.textPrimary,
                      size: 42,
                    ),
                  ),
                if (selected != null)
                  Positioned(
                    left: selected!.dx * w - (useIcon ? 21 : markerWidth / 2),
                    top: selected!.dy * h - (useIcon ? 21 : markerHeight / 2),
                    child: useIcon
                        ? Icon(
                            Icons.center_focus_strong_rounded,
                            color: context.appColors.textPrimary,
                            size: 42,
                          )
                        : Container(
                            width: markerWidth,
                            height: markerHeight,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(
                                markerHeight / 2,
                              ),
                              color: isHit
                                  ? context.appColors.success
                                  : context.appColors.error,
                            ),
                          ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
