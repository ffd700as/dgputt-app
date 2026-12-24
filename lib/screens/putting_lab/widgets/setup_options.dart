import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/experiment.dart';
import 'package:dgputt/providers/putting_lab/experiment_setup_provider.dart';
import 'package:dgputt/screens/compete/matches/widgets/match_setup_widgets.dart';
import 'package:dgputt/screens/putting_lab/add_putter_screen.dart';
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
            '${setup.rows.length} of ${LabExperiment.maxOptions}',
          ),
        ],
      ),
      const VerticalGap.small(),
      for (final (int i, SetupOption option) in setup.rows.indexed)
        Padding(
          key: ObjectKey(option),
          padding: EdgeInsets.only(bottom: context.appSpacing.verticalSm),
          child: _OptionRow(setup: setup, index: i, option: option),
        ),
      if (setup.options == null)
        AppText.bodySmall(
          setup.isPutters
              ? 'Pick a putter for every option.'
              : 'Every option needs a name of its own.',
          textAlign: TextAlign.center,
        ),
      Wrap(
        alignment: setup.isPutters
            ? WrapAlignment.spaceBetween
            : WrapAlignment.center,
        children: [
          AppButton.text(
            label: 'Add an option',
            icon: Icons.add,
            disabled: !setup.canAdd,
            onPressed: setup.add,
          ),
          if (setup.isPutters)
            AppButton.text(
              label: 'Your putters',
              icon: Icons.bar_chart,
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => const PuttersScreen()),
              ),
            ),
        ],
      ),
    ],
  );
}

/// An option that is picked from a list, or typed.
class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.setup,
    required this.index,
    required this.option,
  });

  final ExperimentSetupProvider setup;
  final int index;
  final SetupOption option;

  static const int _longestName = 24;

  void _addPutter(BuildContext context) => Navigator.push(
    context,
    MaterialPageRoute<String>(
      builder: (_) => AddPutterScreen(
        catalog: setup.lab.catalog,
        onAdd: (String mold, String plastic) =>
            setup.addPutter(option, mold, plastic),
      ),
    ),
  );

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
                      initialValue: option.value,
                      maxLength: _longestName,
                      textCapitalization: TextCapitalization.sentences,
                      onChanged: (String name) => setup.change(option, name),
                      decoration: InputDecoration(
                        isDense: true,
                        counterText: '',
                        hintText: 'Option ${labLetters[index]}',
                      ),
                    ),
                  ),
                ],
              )
            : setup.isPutters
            ? LabPulldown<String>(
                label: 'Option ${labLetters[index]}',
                leading: LabOptionBadge(index),
                values: setup.choicesFor(option),
                selected: setup.putterOf(option)?.id,
                labelOf: (String id) => setup.lab.putter(id)!.shortName,
                detailOf: (String id) => setup.lab.putter(id)!.secondLine,
                onSelected: (String id) => setup.change(option, id),
                action: (
                  label: 'Add a putter',
                  onTap: () => _addPutter(context),
                ),
              )
            : LabPulldown<String>(
                label: 'Option ${labLetters[index]}',
                leading: LabOptionBadge(index),
                values: setup.choicesFor(option),
                selected: option.value,
                labelOf: (String name) => name,
                onSelected: (String name) => setup.change(option, name),
              ),
      ),
      if (setup.canRemove)
        IconButton(
          icon: const Icon(Icons.close, size: 18),
          tooltip: 'Remove option ${labLetters[index]}',
          onPressed: () => setup.remove(option),
        ),
    ],
  );
}
