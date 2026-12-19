import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:material_ui/material_ui.dart';

/// The main button for a setup step, shown at the bottom while that step is
/// the one up next.
class TdSetupAction {
  const TdSetupAction({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.isLoading = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final bool isLoading;
}

/// One step of getting round 1 ready. Whether it shows as done, up next or
/// locked is worked out by [TdSetupChecklist] from [done] and the steps
/// before it.
class TdSetupStep {
  const TdSetupStep({
    required this.title,
    required this.done,
    required this.currentText,
    required this.waitText,
    required this.action,
    this.doneText = '',
    this.editLabel,
    this.onEdit,
    this.inline,
  });

  final String title;
  final bool done;
  final String doneText;
  final String currentText;

  /// What a locked step is waiting for, such as "Needs teams first".
  final String waitText;
  final TdSetupAction action;

  /// A link on a finished step, such as Edit or Redo.
  final String? editLabel;
  final VoidCallback? onEdit;

  /// Extra content shown under the step while it is up next, such as the
  /// choice the main button acts on.
  final Widget? inline;
}

enum _StepState { done, current, later }

/// Getting a round ready as an ordered checklist. Only the step up next has
/// the main button; later steps are locked and say what they wait for, and
/// finished steps keep their Edit link. A step that stops being done (a
/// late check-in, say) becomes the step up next again.
class TdSetupChecklist extends StatelessWidget {
  const TdSetupChecklist({
    super.key,
    required this.steps,
    this.readySubtitle = 'Everything is set. Edit any step before you start.',
    this.below,
  });

  final List<TdSetupStep> steps;
  final String readySubtitle;

  /// Shown under the checklist, such as the matches a step has drawn.
  final Widget? below;

  @override
  Widget build(BuildContext context) {
    final List<_StepState> states = [];
    bool blocked = false;
    for (final TdSetupStep step in steps) {
      states.add(
        blocked
            ? _StepState.later
            : step.done
            ? _StepState.done
            : _StepState.current,
      );
      if (!step.done) blocked = true;
    }
    final int currentIndex = states.indexOf(_StepState.current);
    final TdSetupAction? action = currentIndex < 0
        ? null
        : steps[currentIndex].action;
    final int nextIndex = states.indexOf(_StepState.later);
    final bool allReady = currentIndex == steps.length - 1;
    final colors = context.appColors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(
                      context.appDimensions.radiusCard,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: context.appDimensions.paddingCard,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AppText.heading2(
                              allReady
                                  ? 'Round 1 is ready'
                                  : 'Get round 1 ready',
                            ),
                            AppText.label(
                              allReady
                                  ? readySubtitle
                                  : 'Do these in order. Each step saves as '
                                        'you go.',
                              color: colors.textMuted,
                            ),
                          ],
                        ),
                      ),
                      for (int i = 0; i < steps.length; i++)
                        _StepRow(
                          step: steps[i],
                          state: states[i],
                          number: i + 1,
                        ),
                    ],
                  ),
                ),
                if (below != null) ...[const VerticalGap.small(), below!],
              ],
            ),
          ),
        ),
        const VerticalGap.small(),
        if (action != null)
          AppButton.primary(
            label: action.label,
            icon: action.icon,
            isLoading: action.isLoading,
            width: double.infinity,
            onPressed: action.onPressed,
          ),
        if (nextIndex >= 0) ...[
          const VerticalGap.tiny(),
          AppText.label(
            'Next: ${steps[nextIndex].title.toLowerCase()}',
            textAlign: TextAlign.center,
            color: colors.textMuted,
          ),
        ],
      ],
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.step,
    required this.state,
    required this.number,
  });

  final TdSetupStep step;
  final _StepState state;
  final int number;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final bool current = state == _StepState.current;
    final bool later = state == _StepState.later;
    final bool done = state == _StepState.done;
    final String subtitle = switch (state) {
      _StepState.done => step.doneText,
      _StepState.current => step.currentText,
      _StepState.later => step.waitText,
    };

    final Widget marker = Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: switch (state) {
          _StepState.done => colors.success,
          _StepState.current => colors.ctaPrimary,
          _StepState.later => colors.textMuted.withValues(alpha: 0.15),
        },
      ),
      child: done
          ? Icon(Icons.check, size: 18, color: colors.onSuccess)
          : AppText.label(
              '$number',
              fontWeight: FontWeight.bold,
              color: current ? colors.onCtaPrimary : colors.textMuted,
            ),
    );

    return Semantics(
      label: switch (state) {
        _StepState.done => 'Step $number, done',
        _StepState.current => 'Step $number, up next',
        _StepState.later => 'Step $number, locked',
      },
      child: Container(
        decoration: BoxDecoration(
          color: current ? colors.ctaPrimary.withValues(alpha: 0.08) : null,
          border: Border(
            top: BorderSide(color: colors.textMuted.withValues(alpha: 0.15)),
          ),
        ),
        padding: EdgeInsets.symmetric(
          horizontal: context.appDimensions.paddingCard.left,
          vertical: 12,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                marker,
                const HorizontalGap.small(),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppText.body(
                        step.title,
                        fontWeight: current ? FontWeight.bold : null,
                        color: later ? colors.textMuted : null,
                      ),
                      if (subtitle.isNotEmpty)
                        AppText.label(subtitle, color: colors.textMuted),
                    ],
                  ),
                ),
                if (done && step.onEdit != null && step.editLabel != null)
                  AppButton.text(
                    label: step.editLabel!,
                    size: AppButtonSize.compact,
                    onPressed: step.onEdit,
                  )
                else if (later)
                  Icon(Icons.lock_outline, size: 18, color: colors.textMuted),
              ],
            ),
            if (current && step.inline != null)
              Padding(
                // Lines the content up under the step's text, past the marker.
                padding: const EdgeInsets.only(left: 36, top: 8),
                child: step.inline!,
              ),
          ],
        ),
      ),
    );
  }
}

/// A radio-style choice for the content of a setup step, such as Swiss or
/// Round Robin.
class TdSetupOption extends StatelessWidget {
  const TdSetupOption({
    super.key,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.badge,
  });

  final String title;
  final String subtitle;
  final bool selected;

  /// Null leaves the option shown but not selectable.
  final VoidCallback? onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final bool enabled = onTap != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        button: true,
        selected: selected,
        enabled: enabled,
        child: Material(
          color: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              context.appDimensions.radiusCard,
            ),
            side: BorderSide(
              color: selected
                  ? colors.ctaPrimary
                  : colors.textMuted.withValues(alpha: 0.3),
              width: selected ? 2 : 1,
            ),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(
              context.appDimensions.radiusCard,
            ),
            child: Opacity(
              opacity: enabled ? 1 : 0.55,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Icon(
                      selected
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      size: 20,
                      color: selected ? colors.ctaPrimary : colors.textMuted,
                    ),
                    const HorizontalGap.small(),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AppText.body(title, fontWeight: FontWeight.bold),
                          AppText.label(subtitle, color: colors.textMuted),
                        ],
                      ),
                    ),
                    if (badge != null) ...[
                      const HorizontalGap.small(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: colors.successMuted,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: AppText.label(
                          badge!,
                          fontWeight: FontWeight.bold,
                          color: colors.success,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A plain list of the matches a setup step has drawn, so the TD can look
/// them over before starting.
class TdSetupMatchList extends StatelessWidget {
  const TdSetupMatchList({
    super.key,
    required this.title,
    required this.matches,
  });

  final String title;

  /// One "A vs B" pair per match, in board order.
  final List<(String, String)> matches;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(context.appDimensions.radiusCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: context.appDimensions.paddingCard,
            child: Row(
              children: [
                Expanded(child: AppText.heading2(title)),
                AppText.label(
                  '${matches.length} ${matches.length == 1 ? 'match' : 'matches'}',
                  color: colors.textMuted,
                ),
              ],
            ),
          ),
          for (int i = 0; i < matches.length; i++)
            Container(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: colors.textMuted.withValues(alpha: 0.15),
                  ),
                ),
              ),
              padding: EdgeInsets.symmetric(
                horizontal: context.appDimensions.paddingCard.left,
                vertical: 8,
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 32,
                    child: AppText.label('${i + 1}', color: colors.textMuted),
                  ),
                  Expanded(
                    child: AppText.bodySmall(
                      '${matches[i].$1}  vs  ${matches[i].$2}',
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
