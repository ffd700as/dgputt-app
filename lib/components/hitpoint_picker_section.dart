import 'package:material_ui/material_ui.dart';

import '../screens/round/views/round_page_view/components/basket_point_picker.dart';
import '../models/round/basket_point.dart';
import '../utils/basket_point_utils.dart';
import '../design_system/app_text.dart';
import '../design_system/app_theme_extension.dart';

/// Self-contained hitpoint / misspoint picker section.
///
/// Manages its own grid and aim toggles. Calls [onSelected] with the raw
/// normalized [Offset] and the snapped [BasketPoint] whenever the user taps
/// the basket image, and [onCleared] when the user clears the selection.
class HitpointPickerSection extends StatefulWidget {
  final bool isHit;
  final Offset? selected;
  final ValueChanged<({Offset offset, BasketPoint point})> onSelected;
  final VoidCallback onCleared;

  final Offset? aimPoint;

  /// When false the "Hitpoint / Misspoint" title row is hidden.
  /// Grid and aim toggles remain visible as a compact row at the top.
  final bool showTitle;

  const HitpointPickerSection({
    super.key,
    required this.isHit,
    required this.selected,
    required this.onSelected,
    required this.onCleared,
    required this.aimPoint,
    this.showTitle = true,
  });

  @override
  State<HitpointPickerSection> createState() => _HitpointPickerSectionState();
}

class _HitpointPickerSectionState extends State<HitpointPickerSection> {
  bool _showGrid = false;
  bool _showAim = false;

  @override
  Widget build(BuildContext context) {
    final aimPoint = _showAim ? widget.aimPoint : null;

    return Column(
      children: [
        if (widget.showTitle)
          Stack(
            alignment: Alignment.center,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AppText.body(
                    widget.isHit ? 'Hitpoint' : 'Misspoint',
                    fontWeight: FontWeight.bold,
                  ),
                  IconButton(
                    splashRadius: 16,
                    iconSize: 16,
                    icon: const Icon(Icons.clear),
                    tooltip: 'Clear hit/miss point',
                    onPressed: widget.onCleared,
                  ),
                ],
              ),
              Positioned(
                right: 0,
                child: Row(
                  children: [
                    IconButton(
                      icon: Icon(
                        Icons.grid_on,
                        color: _showGrid
                            ? context.appColors.secondary
                            : context.appColors.onSurface,
                      ),
                      onPressed: () => setState(() => _showGrid = !_showGrid),
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.center_focus_strong,
                        color: _showAim
                            ? context.appColors.secondary
                            : context.appColors.onSurface,
                      ),
                      onPressed: () => setState(() => _showAim = !_showAim),
                    ),
                  ],
                ),
              ),
            ],
          )
        else
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              IconButton(
                icon: Icon(
                  Icons.grid_on,
                  color: _showGrid
                      ? context.appColors.secondary
                      : context.appColors.onSurface,
                ),
                onPressed: () => setState(() => _showGrid = !_showGrid),
              ),
              IconButton(
                icon: Icon(
                  Icons.center_focus_strong,
                  color: _showAim
                      ? context.appColors.secondary
                      : context.appColors.onSurface,
                ),
                onPressed: () => setState(() => _showAim = !_showAim),
              ),
              IconButton(
                splashRadius: 16,
                iconSize: 16,
                icon: const Icon(Icons.clear),
                tooltip: 'Clear point',
                onPressed: widget.onCleared,
              ),
            ],
          ),
        BasketPointPicker(
          isHit: widget.isHit,
          selected: widget.selected,
          onSelected: (offset) {
            final point = widget.isHit
                ? basketHitPoint(offset)
                : basketMissPoint(offset);
            widget.onSelected((offset: offset, point: point));
          },
          showGrid: _showGrid,
          aimPoint: aimPoint,
        ),
      ],
    );
  }
}
