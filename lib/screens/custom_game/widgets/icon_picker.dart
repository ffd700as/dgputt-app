import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/models/custom_game_color.dart';
import 'package:dgputt/models/custom_game_icon.dart';
import 'package:material_ui/material_ui.dart';

/// The icon of a game, in its colour. A tap opens every colour and icon there
/// is to choose from.
class IconPicker extends StatelessWidget {
  const IconPicker({
    super.key,
    required this.icon,
    required this.color,
    required this.onIcon,
    required this.onColor,
  });

  final CustomGameIcon icon;
  final CustomGameColor color;
  final ValueChanged<CustomGameIcon> onIcon;
  final ValueChanged<CustomGameColor> onColor;

  /// As high as the name field it stands next to.
  static const double _height = 52;

  Future<void> _choose(BuildContext context) async {
    // The keyboard would cover the icons.
    FocusManager.instance.primaryFocus?.unfocus();
    final chosen = await showModalBottomSheet<CustomGameIcon>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.appColors.background,
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.9,
        child: _IconSheet(icon: icon, color: color, onColor: onColor),
      ),
    );
    if (chosen != null && chosen != icon) onIcon(chosen);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final radius = BorderRadius.circular(context.appDimensions.radiusCard);
    return Tooltip(
      message: 'Change icon and colour',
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
                  Icon(icon.data, color: color.of(context), size: 30),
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

/// A colour is used as it is tapped. An icon also closes the sheet.
class _IconSheet extends StatefulWidget {
  const _IconSheet({
    required this.icon,
    required this.color,
    required this.onColor,
  });

  final CustomGameIcon icon;
  final CustomGameColor color;
  final ValueChanged<CustomGameColor> onColor;

  @override
  State<_IconSheet> createState() => _IconSheetState();
}

class _IconSheetState extends State<_IconSheet> {
  late CustomGameColor _color = widget.color;

  static const double _cellSize = 60;

  @override
  Widget build(BuildContext context) {
    final gap = context.appSpacing.verticalSm;
    return Padding(
      padding: context.appDimensions.paddingPage.copyWith(bottom: 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: AppText.heading2('Colour and icon')),
              IconButton(
                tooltip: 'Close',
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          Wrap(
            children: [
              for (final color in CustomGameColor.values) _swatch(color),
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

  Widget _swatch(CustomGameColor color) {
    final chosen = color == _color;
    return IconButton(
      tooltip: color.label,
      isSelected: chosen,
      icon: Icon(
        chosen ? Icons.check_circle : Icons.circle,
        size: 36,
        color: color.of(context),
      ),
      onPressed: () {
        setState(() => _color = color);
        widget.onColor(color);
      },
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
        final chosen = icon == widget.icon;
        return IconButton(
          tooltip: icon.label,
          isSelected: chosen,
          icon: Icon(icon.data, size: 28),
          color: chosen ? colors.onPrimary : _color.of(context),
          style: IconButton.styleFrom(
            backgroundColor: chosen ? colors.primary : null,
          ),
          onPressed: () => Navigator.of(context).pop(icon),
        );
      },
    );
  }
}
