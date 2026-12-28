import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:material_ui/material_ui.dart';

/// A page of the yearly recap under its heading.
class YearRecapPage extends StatelessWidget {
  const YearRecapPage({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      AppText.heading1(title, textAlign: TextAlign.center),
      for (final child in children) ...[const VerticalGap.medium(), child],
    ],
  );
}

/// The white panel the yearly recap's content sits on.
class YearRecapPanel extends StatelessWidget {
  const YearRecapPanel({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: context.appDimensions.paddingCard,
    decoration: BoxDecoration(
      color: context.appColors.surface,
      borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
    ),
    child: child,
  );
}

/// One number of the year on a panel: the value, what it is, and optionally
/// how it changed.
class YearRecapStat extends StatelessWidget {
  const YearRecapStat({
    super.key,
    required this.value,
    required this.label,
    this.change,
    this.icon,
    this.iconColor,
  });

  final String value;
  final String label;
  final Widget? change;

  /// Drawn over the value.
  final IconData? icon;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) => YearRecapPanel(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Icon(icon, color: iconColor),
          const VerticalGap.tiny(),
        ],
        FittedBox(
          fit: BoxFit.scaleDown,
          child: AppText.heading2(value, fontWeight: FontWeight.bold),
        ),
        AppText.bodySmall(label, textAlign: TextAlign.center),
        if (change != null) FittedBox(fit: BoxFit.scaleDown, child: change),
      ],
    ),
  );
}

/// Stats side by side, equally tall.
class YearRecapStatRow extends StatelessWidget {
  const YearRecapStatRow({super.key, required this.stats});

  final List<Widget> stats;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, stat) in stats.indexed) ...[
          if (i > 0) const HorizontalGap.medium(),
          Expanded(child: stat),
        ],
      ],
    ),
  );
}
