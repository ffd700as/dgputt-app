import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/providers/putting_lab/putting_lab_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// `78%`.
String labPercent(double rate) => '${(100 * rate).round()}%';

/// A chance, never told as certain: `82%`, or `<1%` and `>99%` at the ends.
String labChance(double chance) => chance < 0.01
    ? '<1%'
    : chance > 0.99
    ? '>99%'
    : labPercent(chance);

/// `1 putt`, `2 putts`.
String labCount(int count, String noun) =>
    '$count $noun${count == 1 ? '' : 's'}';

/// A plain card in the color of the page's other cards.
class LabCard extends StatelessWidget {
  const LabCard({super.key, required this.child, this.tint, this.onTap});

  final Widget child;

  /// Mixed into the card's color.
  final Color? tint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Color surface = context.appColors.surface;
    final Color? tint = this.tint;
    return Material(
      color: tint == null
          ? surface
          : Color.alphaBlend(tint.withValues(alpha: 0.12), surface),
      borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: context.appDimensions.paddingCard,
          child: child,
        ),
      ),
    );
  }
}

/// The tinted card with the news on top of a page.
class LabHeadline extends StatelessWidget {
  const LabHeadline({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.body,
    this.child,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String body;
  final Widget? child;

  @override
  Widget build(BuildContext context) => LabCard(
    tint: color,
    child: SizedBox(
      width: double.infinity,
      child: Column(
        children: [
          Icon(icon, size: 44, color: color),
          const VerticalGap.small(),
          AppText.heading1(title, textAlign: TextAlign.center),
          const VerticalGap.small(),
          AppText.body(body, textAlign: TextAlign.center),
          if (child case final Widget child) ...[
            const VerticalGap.medium(),
            child,
          ],
        ],
      ),
    ),
  );
}

/// How far an experiment is on its way to an answer.
class LabProgressBar extends StatelessWidget {
  const LabProgressBar(this.progress, {super.key});

  final double progress;

  @override
  Widget build(BuildContext context) {
    final Color color = context.gameColors.puttingLab;
    return LinearProgressIndicator(
      value: progress,
      minHeight: 8,
      color: color,
      backgroundColor: color.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
      semanticsLabel: 'On the way to an answer',
      semanticsValue: labPercent(progress),
    );
  }
}

class LabLoadFailed extends StatelessWidget {
  const LabLoadFailed({super.key, required this.what, required this.onRetry});

  final String what;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: context.appDimensions.paddingPage,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppText.body(
            'Could not load $what. Check your connection.',
            textAlign: TextAlign.center,
          ),
          const VerticalGap.medium(),
          AppButton.primary(label: 'Try again', onPressed: onRetry),
        ],
      ),
    ),
  );
}

/// A field that opens a menu, like the distance picker of a match, for
/// anything with a name.
class LabPulldown<T> extends StatelessWidget {
  const LabPulldown({
    super.key,
    required this.label,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
    this.leading,
    this.detailOf,
    this.action,
  });

  final String label;
  final List<T> values;
  final T? selected;
  final String Function(T) labelOf;
  final ValueChanged<T> onSelected;

  /// Takes the place of [label], which is then only read aloud.
  final Widget? leading;

  /// Smaller text after the name, which is then always bold.
  final String Function(T)? detailOf;

  /// Something else to do, at the bottom of the menu.
  final ({String label, VoidCallback onTap})? action;

  Widget _name(
    BuildContext context,
    T value, {
    bool bold = false,
    bool oneLine = false,
  }) {
    final String name = labelOf(value);
    final int? maxLines = oneLine ? 1 : null;
    final TextOverflow? overflow = oneLine ? TextOverflow.ellipsis : null;
    if (detailOf case final String Function(T) detailOf) {
      return Text.rich(
        TextSpan(
          text: name,
          style: context.appText.body.copyWith(fontWeight: FontWeight.bold),
          children: [
            TextSpan(
              text: ' ${detailOf(value)}',
              style: context.appText.bodySmall.copyWith(
                fontWeight: FontWeight.normal,
              ),
            ),
          ],
        ),
        maxLines: maxLines,
        overflow: overflow,
        // As much as other text grows.
        textScaler: MediaQuery.textScalerOf(context)
            .clamp(minScaleFactor: 1, maxScaleFactor: 1.3),
      );
    }
    return AppText.body(
      name,
      fontWeight: bold ? FontWeight.bold : FontWeight.normal,
      maxLines: maxLines,
      overflow: overflow,
      textAlign: oneLine && leading == null ? TextAlign.end : TextAlign.start,
    );
  }

  @override
  Widget build(BuildContext context) {
    final T? selected = this.selected;
    final BorderRadius radius = BorderRadius.circular(
      context.appDimensions.radiusButton,
    );
    final Color muted = context.appColors.textMuted;
    return PopupMenuButton<T>(
      tooltip: label,
      initialValue: selected,
      onSelected: onSelected,
      position: PopupMenuPosition.under,
      borderRadius: radius,
      color: context.appColors.surface,
      itemBuilder: (BuildContext context) => [
        for (final T value in values)
          PopupMenuItem<T>(
            value: value,
            child: Row(
              children: [
                Expanded(child: _name(context, value, bold: value == selected)),
                if (value == selected)
                  Icon(
                    Icons.check,
                    size: 18,
                    color: context.appColors.ctaPrimary,
                  ),
              ],
            ),
          ),
        if (action case (:final String label, :final VoidCallback onTap)) ...[
          if (values.isNotEmpty) const PopupMenuDivider(),
          PopupMenuItem<T>(
            onTap: onTap,
            child: Row(
              children: [
                Icon(Icons.add, size: 18, color: context.appColors.ctaPrimary),
                const HorizontalGap.small(),
                Expanded(
                  child: AppText.body(
                    label,
                    fontWeight: FontWeight.bold,
                    color: context.appColors.ctaPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
      child: Container(
        constraints: BoxConstraints(
          minHeight: context.appDimensions.buttonHeightCompact,
        ),
        padding: EdgeInsets.all(context.appSpacing.verticalSm),
        decoration: BoxDecoration(
          color: context.appColors.background,
          borderRadius: radius,
          border: Border.all(color: muted.withValues(alpha: 0.24)),
        ),
        child: Row(
          children: [
            if (leading case final Widget leading) ...[
              leading,
              const HorizontalGap.small(),
            ],
            // Something in front says as much as the label.
            if (leading == null) ...[
              AppText.bodySmall(label, color: muted),
              const HorizontalGap.small(),
            ],
            Expanded(
              child: selected == null
                  ? AppText.body('Pick one', color: muted)
                  : _name(context, selected, bold: true, oneLine: true),
            ),
            const HorizontalGap.tiny(),
            Icon(Icons.expand_more, color: muted, size: 18),
          ],
        ),
      ),
    );
  }
}

/// A page with its buttons always in reach at the bottom. Says so on top when
/// something still waits to be saved.
class LabPage extends StatelessWidget {
  const LabPage({super.key, required this.children, this.buttons = const []});

  final List<Widget> children;
  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) {
    final EdgeInsets page = context.appDimensions.paddingPage;
    final bool waiting = context.select(
      (PuttingLabProvider lab) => lab.isWaiting,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (waiting)
          Padding(
            padding: page.copyWith(
              top: context.appSpacing.verticalSm,
              bottom: context.appSpacing.verticalSm,
            ),
            child: AppText.bodySmall(
              'Not everything is saved yet. Keep the app open until you are '
              'online again.',
              color: context.appColors.error,
              textAlign: TextAlign.center,
            ),
          ),
        Expanded(
          child: SingleChildScrollView(
            padding: page,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
        if (buttons.isNotEmpty)
          Padding(
            padding: page.copyWith(
              top: context.appSpacing.verticalSm,
              bottom: context.appSpacing.verticalSm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: context.appSpacing.verticalSm,
              children: buttons,
            ),
          ),
      ],
    );
  }
}
