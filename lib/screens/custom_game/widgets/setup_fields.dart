import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// The number and title of a step in setting up a game.
class SetupHeading extends StatelessWidget {
  const SetupHeading({
    super.key,
    required this.number,
    required this.title,
    this.trailing,
  });

  final int number;
  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Row(
      children: [
        CircleAvatar(
          radius: 14,
          backgroundColor: colors.ctaPrimary.withValues(alpha: 0.15),
          child: AppText.body(
            '$number',
            color: colors.ctaPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        const HorizontalGap.small(),
        Expanded(child: AppText.heading2(title)),
        if (trailing case final text?)
          AppText.body(text, color: colors.textMuted),
      ],
    );
  }
}

/// Settings that belong together, with a line between them.
class SetupCard extends StatelessWidget {
  const SetupCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    clipBehavior: Clip.antiAlias,
    child: SetupLines(children: children),
  );
}

/// [children] below each other with a line between them.
class SetupLines extends StatelessWidget {
  const SetupLines({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, child) in children.indexed) ...[
        if (i > 0)
          Divider(
            height: 1,
            thickness: 1,
            color: context.appColors.textMuted.withAlpha(60),
          ),
        child,
      ],
    ],
  );
}

/// A line that opens more settings below it. [summary] says what they are set
/// to, so nothing is hidden while it is closed.
class SetupExpander extends StatefulWidget {
  const SetupExpander({
    super.key,
    this.title = 'More options',
    required this.summary,
    required this.children,
  });

  final String title;
  final String summary;
  final List<Widget> children;

  @override
  State<SetupExpander> createState() => _SetupExpanderState();
}

class _SetupExpanderState extends State<SetupExpander> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final muted = context.appColors.textMuted;
    return SetupLines(
      children: [
        Semantics(
          expanded: _open,
          child: InkWell(
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: _SetupPadding.of(context),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppText.body(widget.title, fontWeight: FontWeight.bold),
                        AppText.bodySmall(widget.summary, color: muted),
                      ],
                    ),
                  ),
                  Icon(
                    _open ? Icons.expand_less : Icons.expand_more,
                    color: muted,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_open) ...widget.children,
      ],
    );
  }
}

abstract final class _SetupPadding {
  static EdgeInsets of(BuildContext context) => EdgeInsets.symmetric(
    horizontal: context.appSpacing.verticalMd,
    vertical: context.appSpacing.verticalSm,
  );
}

/// Explains a setting below it.
class _Help extends StatelessWidget {
  const _Help(this.text);

  final String? text;

  @override
  Widget build(BuildContext context) => switch (text) {
    final text? => Padding(
      padding: EdgeInsets.only(top: context.appSpacing.verticalXs),
      child: AppText.bodySmall(text, color: context.appColors.textMuted),
    ),
    null => const SizedBox.shrink(),
  };
}

/// What is wrong with the setting above it.
class SetupError extends StatelessWidget {
  const SetupError(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final color = context.appColors.error;
    return Semantics(
      liveRegion: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error, color: color, size: 20),
          const HorizontalGap.small(),
          Expanded(
            child: AppText.bodySmall(
              text,
              color: color,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

/// [label] with buttons that lower and raise what is between them.
class _StepperRow extends StatelessWidget {
  const _StepperRow({
    required this.label,
    required this.value,
    required this.onLess,
    required this.onMore,
    this.help,
  });

  final String label;
  final Widget value;
  final VoidCallback? onLess;
  final VoidCallback? onMore;
  final String? help;

  static const double _valueWidth = 72;

  @override
  Widget build(BuildContext context) {
    final color = context.appColors.ctaPrimary;
    return Padding(
      padding: _SetupPadding.of(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: AppText.body(label, fontWeight: FontWeight.bold)),
              IconButton(
                tooltip: 'Decrease ${label.toLowerCase()}',
                color: color,
                icon: const Icon(Icons.remove_circle),
                onPressed: onLess,
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: _valueWidth),
                child: value,
              ),
              IconButton(
                tooltip: 'Increase ${label.toLowerCase()}',
                color: color,
                icon: const Icon(Icons.add_circle),
                onPressed: onMore,
              ),
            ],
          ),
          _Help(help),
        ],
      ),
    );
  }
}

/// Steps through [values], in the order they are given.
class SetupStepper<T> extends StatelessWidget {
  const SetupStepper({
    super.key,
    required this.label,
    required this.values,
    required this.value,
    required this.onChanged,
    this.textOf,
    this.help,
  });

  final String label;
  final List<T> values;
  final T value;
  final ValueChanged<T> onChanged;
  final String Function(T value)? textOf;
  final String? help;

  @override
  Widget build(BuildContext context) {
    final at = values.indexOf(value);
    return _StepperRow(
      label: label,
      help: help,
      onLess: at > 0 ? () => onChanged(values[at - 1]) : null,
      onMore: at < values.length - 1 ? () => onChanged(values[at + 1]) : null,
      value: AppText.body(
        textOf?.call(value) ?? '$value',
        textAlign: TextAlign.center,
        fontWeight: FontWeight.bold,
      ),
    );
  }
}

/// A whole number that can be typed as well as stepped. An emptied field gives
/// one below [min], so it isn't taken for the number that was there.
class SetupNumber extends StatefulWidget {
  const SetupNumber({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.help,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;
  final String? help;

  @override
  State<SetupNumber> createState() => _SetupNumberState();
}

class _SetupNumberState extends State<SetupNumber> {
  late final TextEditingController _text = TextEditingController(
    text: _textOf(widget.value),
  );

  String _textOf(int value) => value < widget.min ? '' : '$value';

  int _valueOf(String text) => switch (int.tryParse(text)) {
    final n? when n >= widget.min => n,
    _ => widget.min - 1,
  };

  @override
  void didUpdateWidget(SetupNumber old) {
    super.didUpdateWidget(old);
    // Not while it says the same, so typing keeps its cursor.
    if (_valueOf(_text.text) != widget.value) {
      _text.text = _textOf(widget.value);
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final value = widget.value;
    return _StepperRow(
      label: widget.label,
      help: widget.help,
      onLess: value > widget.min ? () => widget.onChanged(value - 1) : null,
      onMore: value < widget.max ? () => widget.onChanged(value + 1) : null,
      value: SizedBox(
        width: _StepperRow._valueWidth,
        child: Semantics(
          label: widget.label,
          child: TextField(
            controller: _text,
            textAlign: TextAlign.center,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter('${widget.max}'.length),
            ],
            decoration: const InputDecoration(isDense: true),
            onChanged: (text) => widget.onChanged(_valueOf(text)),
          ),
        ),
      ),
    );
  }
}

/// A choice between a few [values]. [selected] is null when it only does
/// something, without anything being chosen.
class SetupChoice<T extends Object> extends StatelessWidget {
  const SetupChoice({
    super.key,
    required this.label,
    required this.values,
    required this.selected,
    required this.textOf,
    required this.onChanged,
    this.help,
  });

  final String label;
  final List<T> values;
  final T? selected;
  final String Function(T value) textOf;
  final ValueChanged<T> onChanged;
  final String? help;

  @override
  Widget build(BuildContext context) => Padding(
    padding: _SetupPadding.of(context),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppText.body(label, fontWeight: FontWeight.bold),
        const VerticalGap.small(),
        LayoutBuilder(
          builder: (context, box) {
            final width = box.maxWidth / values.length;
            return DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(
                  context.appDimensions.radiusMedium,
                ),
                border: Border.all(
                  color: context.appColors.textMuted.withAlpha(120),
                ),
              ),
              child: ToggleButtons(
                borderRadius: BorderRadius.circular(
                  context.appDimensions.radiusMedium,
                ),
                constraints: BoxConstraints(
                  minHeight: 44,
                  minWidth: width,
                  maxWidth: width,
                ),
                isSelected: [for (final v in values) v == selected],
                onPressed: (i) {
                  if (values[i] != selected) onChanged(values[i]);
                },
                children: [
                  // Wraps, so a longer choice is never cut off.
                  for (final v in values)
                    Padding(
                      padding: EdgeInsets.all(context.appSpacing.verticalXs),
                      child: Text(
                        textOf(v),
                        textAlign: TextAlign.center,
                        style: context.appText.bodySmall.copyWith(
                          fontWeight: FontWeight.w600,
                          color: v == selected
                              ? context.appColors.onCtaPrimary
                              : context.appColors.textPrimary,
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
        _Help(help),
      ],
    ),
  );
}

class SetupSwitch extends StatelessWidget {
  const SetupSwitch({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.help,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  final String? help;

  @override
  Widget build(BuildContext context) => SwitchListTile.adaptive(
    activeTrackColor: context.appColors.ctaPrimary,
    contentPadding: EdgeInsets.symmetric(
      horizontal: context.appSpacing.verticalMd,
    ),
    title: AppText.body(label, fontWeight: FontWeight.bold),
    subtitle: switch (help) {
      final help? => AppText.bodySmall(
        help,
        color: context.appColors.textMuted,
      ),
      null => null,
    },
    value: value,
    onChanged: onChanged,
  );
}
