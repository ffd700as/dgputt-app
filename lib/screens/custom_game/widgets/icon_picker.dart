import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/models/custom_game_icon.dart';
import 'package:material_ui/material_ui.dart';

/// The icon of a game. A tap opens every icon there is to choose from.
class IconPicker extends StatelessWidget {
  const IconPicker({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final CustomGameIcon selected;
  final ValueChanged<CustomGameIcon> onChanged;

  /// As high as the name field it stands next to.
  static const double _height = 52;

  Future<void> _choose(BuildContext context) async {
    // The keyboard would cover the icons.
    FocusManager.instance.primaryFocus?.unfocus();
    final icon = await showModalBottomSheet<CustomGameIcon>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.appColors.background,
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.9,
        child: _IconSheet(selected: selected),
      ),
    );
    if (icon != null && icon != selected) onChanged(icon);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final radius = BorderRadius.circular(context.appDimensions.radiusCard);
    return Tooltip(
      message: 'Change icon',
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: colors.textMuted),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: () => _choose(context),
          child: SizedBox(
            height: _height,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: context.appSpacing.verticalSm,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(selected.data, color: colors.ctaPrimary, size: 30),
                  Icon(Icons.expand_more, color: colors.textMuted, size: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _IconSheet extends StatelessWidget {
  const _IconSheet({required this.selected});

  final CustomGameIcon selected;

  static const double _cellSize = 60;

  @override
  Widget build(BuildContext context) {
    final gap = context.appSpacing.verticalSm;
    return Padding(
      padding: context.appDimensions.paddingPage.copyWith(bottom: 0),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: AppText.heading2('Choose icon')),
              IconButton(
                tooltip: 'Close',
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          Expanded(
            child: CustomScrollView(
              slivers: [
                for (final group in IconGroup.values) ...[
                  SliverPadding(
                    padding: EdgeInsets.symmetric(vertical: gap),
                    sliver: SliverToBoxAdapter(
                      child: AppText.body(
                        group.label,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  _grid(context, group.icons),
                ],
                SliverSafeArea(
                  top: false,
                  sliver: SliverToBoxAdapter(child: SizedBox(height: gap)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _grid(BuildContext context, List<CustomGameIcon> icons) {
    final colors = context.appColors;
    return SliverGrid.builder(
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: _cellSize,
      ),
      itemCount: icons.length,
      itemBuilder: (context, index) {
        final icon = icons[index];
        final chosen = icon == selected;
        return IconButton(
          tooltip: icon.label,
          isSelected: chosen,
          icon: Icon(icon.data, size: 28),
          color: chosen ? colors.onPrimary : colors.textPrimary,
          style: IconButton.styleFrom(
            backgroundColor: chosen ? colors.primary : null,
          ),
          onPressed: () => Navigator.of(context).pop(icon),
        );
      },
    );
  }
}
