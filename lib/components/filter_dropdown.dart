import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:material_ui/material_ui.dart';

/// One choice in a [FilterDropdown].
class FilterOption<T> {
  const FilterOption({required this.value, required this.label});

  final T value;
  final String label;
}

/// A compact pulldown for filtering what a screen shows.
///
/// It is only as wide as the current choice and has no visible title, so the
/// options must make sense on their own ("All seasons", not "All"). The
/// [semanticLabel] says what is being filtered to screen readers.
class FilterDropdown<T> extends StatelessWidget {
  const FilterDropdown({
    super.key,
    required this.semanticLabel,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final String semanticLabel;
  final List<FilterOption<T>> options;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final int selectedIndex = options.indexWhere((o) => o.value == selected);
    final String label = selectedIndex < 0 ? '' : options[selectedIndex].label;
    final BorderRadius radius = BorderRadius.circular(
      context.appDimensions.radiusButton,
    );

    // The menu works on indexes: a PopupMenuButton reads a null value as
    // "dismissed", and null is a real choice here ("All seasons").
    return PopupMenuButton<int>(
      tooltip: '',
      position: PopupMenuPosition.under,
      initialValue: selectedIndex < 0 ? null : selectedIndex,
      borderRadius: radius,
      onSelected: (index) {
        if (index != selectedIndex) onChanged(options[index].value);
      },
      itemBuilder: (_) => [
        for (int i = 0; i < options.length; i++)
          PopupMenuItem<int>(
            value: i,
            child: AppText.bodySmall(
              options[i].label,
              fontWeight: i == selectedIndex ? FontWeight.bold : null,
            ),
          ),
      ],
      child: Semantics(
        button: true,
        label: '$semanticLabel: $label',
        excludeSemantics: true,
        child: Ink(
          decoration: BoxDecoration(
            color: context.appColors.surface,
            borderRadius: radius,
            border: Border.all(
              color: context.appColors.textPrimary.withValues(alpha: 0.12),
            ),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: kMinInteractiveDimension,
            ),
            child: Padding(
              padding: context.appDimensions.paddingButtonTextCompact,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const HorizontalGap.tiny(),
                  Flexible(
                    child: AppText.bodySmall(
                      label,
                      fontWeight: FontWeight.w600,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const HorizontalGap.tiny(),
                  Icon(
                    Icons.expand_more,
                    size: 20,
                    color: context.appColors.textPrimary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
