import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/experiment.dart';
import 'package:dgputt/models/putter.dart';
import 'package:dgputt/providers/putting_lab/experiment_setup_provider.dart';
import 'package:dgputt/screens/compete/matches/widgets/match_setup_widgets.dart';
import 'package:dgputt/screens/putting_lab/pick_putters_screen.dart';
import 'package:dgputt/screens/putting_lab/putters_screen.dart';
import 'package:dgputt/screens/putting_lab/widgets/lab_option.dart';
import 'package:dgputt/screens/putting_lab/widgets/lab_widgets.dart';
import 'package:material_ui/material_ui.dart';

/// The two to ten options of a new experiment.
class SetupOptions extends StatelessWidget {
  const SetupOptions({super.key, required this.setup});

  final ExperimentSetupProvider setup;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          const Expanded(child: MatchSetupHeading('Options')),
          AppText.bodySmall(
            '${setup.optionCount} of ${LabExperiment.maxOptions}',
          ),
        ],
      ),
      const VerticalGap.small(),
      if (setup.isPutters)
        _Putters(setup: setup)
      else ...[
        for (final (int i, NamedOption option) in setup.named.indexed)
          Padding(
            key: ObjectKey(option),
            padding: EdgeInsets.only(bottom: context.appSpacing.verticalSm),
            child: _NamedRow(setup: setup, index: i, option: option),
          ),
        AppButton.text(
          label: 'Add an option',
          icon: Icons.add,
          disabled: !setup.canAddNamed,
          onPressed: setup.addNamed,
        ),
        if (setup.options == null)
          AppText.bodySmall(
            'Every option needs a name of its own.',
            textAlign: TextAlign.center,
          ),
      ],
    ],
  );
}

/// Who is in so far, and the way to add more.
class _Putters extends StatelessWidget {
  const _Putters({required this.setup});

  final ExperimentSetupProvider setup;

  void _open(BuildContext context, Widget screen) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final double gap = context.appSpacing.verticalSm;
    final List<Putter> putters = setup.selectedPutters;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (putters.length < LabExperiment.minOptions)
          Padding(
            padding: EdgeInsets.only(bottom: gap),
            child: AppText.bodySmall(
              'Add at least ${LabExperiment.minOptions} putters to test.',
            ),
          ),
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints box) => Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final Putter putter in putters)
                SizedBox(
                  width: (box.maxWidth - gap) / 2,
                  child: _PutterChip(
                    putter: putter,
                    onRemove: () => setup.toggle(putter.id),
                  ),
                ),
            ],
          ),
        ),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          children: [
            AppButton.text(
              label: 'Add putters',
              icon: Icons.add,
              onPressed: () => _open(context, PickPuttersScreen(picker: setup)),
            ),
            AppButton.text(
              label: 'Your putters',
              icon: Icons.bar_chart,
              onPressed: () => _open(context, const PuttersScreen()),
            ),
          ],
        ),
      ],
    );
  }
}

class _PutterChip extends StatelessWidget {
  const _PutterChip({required this.putter, required this.onRemove});

  final Putter putter;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.only(left: context.appSpacing.verticalSm),
    decoration: BoxDecoration(
      color: context.appColors.background,
      borderRadius: BorderRadius.circular(context.appDimensions.radiusButton),
      border: Border.all(
        color: context.appColors.textMuted.withValues(alpha: 0.24),
      ),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText.body(
                putter.shortName,
                fontWeight: FontWeight.bold,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              AppText.label(
                putter.secondLine,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        IconButton(
          icon: const Icon(Icons.close, size: 18),
          tooltip: 'Remove ${putter.name}',
          onPressed: onRemove,
        ),
      ],
    ),
  );
}

/// An option that is picked from a list, or typed.
class _NamedRow extends StatelessWidget {
  const _NamedRow({
    required this.setup,
    required this.index,
    required this.option,
  });

  final ExperimentSetupProvider setup;
  final int index;
  final NamedOption option;

  static const int _longestName = 24;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: setup.parameter.isTyped
            ? Row(
                children: [
                  LabOptionBadge(index),
                  const HorizontalGap.small(),
                  Expanded(
                    child: TextFormField(
                      initialValue: option.name,
                      maxLength: _longestName,
                      textCapitalization: TextCapitalization.sentences,
                      onChanged: (String name) => setup.rename(option, name),
                      decoration: InputDecoration(
                        isDense: true,
                        counterText: '',
                        hintText: 'Option ${labLetters[index]}',
                      ),
                    ),
                  ),
                ],
              )
            : LabPulldown<String>(
                label: 'Option ${labLetters[index]}',
                leading: LabOptionBadge(index),
                values: setup.choicesFor(option),
                selected: option.name,
                labelOf: (String name) => name,
                onSelected: (String name) => setup.rename(option, name),
              ),
      ),
      if (setup.canRemoveNamed)
        IconButton(
          icon: const Icon(Icons.close, size: 18),
          tooltip: 'Remove option ${labLetters[index]}',
          onPressed: () => setup.removeNamed(option),
        ),
    ],
  );
}
