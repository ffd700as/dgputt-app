import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:material_ui/material_ui.dart';

/// Single-select [ToggleButtons] that stretch to fill the available width,
/// with every option the same width. Use this instead of [SegmentedButton],
/// which the app does not use.
///
/// The group sits on the surface colour with the same outline and radius as a
/// text field, so it reads as one control next to the form fields around it.
class FullWidthToggleButtons<T> extends StatelessWidget {
  const FullWidthToggleButtons({
    super.key,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onChanged,
  });

  final List<T> values;
  final T selected;
  final String Function(T value) labelOf;
  final ValueChanged<T> onChanged;

  // Matches the text field outline in lib/theme/widgets/input_decoration.dart.
  static const double _radius = 8;

  @override
  Widget build(BuildContext context) {
    final BorderRadius radius = BorderRadius.circular(_radius);
    return Container(
      decoration: BoxDecoration(
        color: context.appColors.surface,
        borderRadius: radius,
      ),
      // The outline is painted on top, so the selected fill at either end
      // does not cover it.
      foregroundDecoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(
          color: context.appColors.textPrimary.withValues(alpha: 0.2),
        ),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints box) {
            final double segmentWidth = box.maxWidth / values.length;
            return ToggleButtons(
              borderRadius: BorderRadius.zero,
              constraints: BoxConstraints(
                minHeight: 44,
                minWidth: segmentWidth,
                maxWidth: segmentWidth,
              ),
              isSelected: [for (final T v in values) v == selected],
              onPressed: (int index) {
                final T picked = values[index];
                if (picked != selected) onChanged(picked);
              },
              children: [
                for (final T v in values)
                  Text(
                    labelOf(v),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
