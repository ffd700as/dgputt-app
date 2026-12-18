import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:material_ui/material_ui.dart';

/// One-of-many picker using the app's themed [ToggleButtons] (official
/// blue fill when selected). Labels are plain [Text] so the theme's
/// selected and disabled colours apply. [onChanged] null disables it.
/// With [expand] the segments share the full available width equally.
class ThemedToggle<T> extends StatelessWidget {
  const ThemedToggle({
    super.key,
    required this.values,
    required this.selected,
    required this.labelFor,
    required this.onChanged,
    this.expand = false,
  });

  final List<T> values;
  final T selected;
  final String Function(T value) labelFor;
  final ValueChanged<T>? onChanged;
  final bool expand;

  Widget _toggle(BuildContext context, {BoxConstraints? constraints}) {
    return ToggleButtons(
      constraints: constraints,
      isSelected: [for (final v in values) v == selected],
      onPressed: onChanged == null
          ? null
          : (i) {
              if (values[i] != selected) onChanged!(values[i]);
            },
      children: [
        for (final v in values)
          Padding(
            padding: context.appDimensions.paddingButtonTextCompact,
            child: expand
                ? FittedBox(fit: BoxFit.scaleDown, child: Text(labelFor(v)))
                : Text(labelFor(v)),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!expand || values.isEmpty) return _toggle(context);
    return LayoutBuilder(
      builder: (context, box) {
        // ToggleButtons draws a border around every segment; leave room for
        // those before splitting the width.
        final double border = ToggleButtonsTheme.of(context).borderWidth ?? 1;
        final double width =
            ((box.maxWidth - border * (values.length + 1)) / values.length)
                .floorToDouble();
        final double minHeight =
            ToggleButtonsTheme.of(context).constraints?.minHeight ?? 44;
        return _toggle(
          context,
          constraints: BoxConstraints(
            minHeight: minHeight,
            minWidth: width,
            maxWidth: width,
          ),
        );
      },
    );
  }
}
