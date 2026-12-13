import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/components/default_dialog.dart';
import 'package:dgputt/components/success_snackbar.dart';
import 'package:dgputt/constants/constants.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/models/routine.dart';
import 'package:dgputt/providers/profile_provider.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';

class PuttingRoutine extends StatefulWidget {
  final ProfileProvider profileProvider;
  const PuttingRoutine({super.key, required this.profileProvider});

  @override
  State<PuttingRoutine> createState() => _PuttingRoutineState();
}

class _PuttingRoutineState extends State<PuttingRoutine> {
  TextEditingController titleController = TextEditingController();
  TextEditingController routineController = TextEditingController();

  void _onReorder(int oldIndex, int newIndex) {
    Provider.of<ProfileProvider>(
      context,
      listen: false,
    ).reorderRoutineStep(oldIndex, newIndex);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      margin: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: context.appColors.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Consumer<ProfileProvider>(
        builder: (context, value, _) {
          return Column(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      routineHeaderAndExplanation(context),
                      IconButton(
                        onPressed: () {
                          if (value.editMode) {
                            value.exitEditModeAndSave();
                          } else {
                            value.enterEditMode();
                          }
                        },
                        style: ButtonStyle(
                          backgroundColor: value.editMode
                              ? WidgetStateProperty.all(
                                  context.appColors.success,
                                )
                              : null,
                        ),
                        icon: value.editMode
                            ? AppText.bodySmall(
                                'Save Routine',
                                fontWeight: FontWeight.bold,
                                color: context.appColors.onSecondary,
                              )
                            : value.isSaving
                            ? const CircularProgressIndicator.adaptive()
                            : const Icon(Icons.edit),
                      ),
                    ],
                  ),
                  value.editMode && value.routine.isNotEmpty
                      ? Text(
                          'Hold, drag and drop steps to change order',
                          style: context.appText.bodySmall.copyWith(
                            color: context.appColors.textPrimary.withValues(
                              alpha: .69,
                            ),
                          ),
                        )
                      : Container(),
                ],
              ),
              value.editMode
                  ? ReorderableListView(
                      physics: const NeverScrollableScrollPhysics(),
                      shrinkWrap: true,
                      onReorder: _onReorder,
                      children: [
                        for (var i = 0; i < value.routine.length; i++)
                          routineListTile(i, value),
                      ],
                    )
                  : Column(
                      children: [
                        for (var i = 0; i < value.routine.length; i++)
                          routineListTile(i, value),
                      ],
                    ),
              (value.editMode && value.routine.length < 5) ||
                      value.routine.isEmpty
                  ? Center(
                      child: IconButton(
                        onPressed: () {
                          // Ensure value.editMode mode is on when adding new puttingRoutines.
                          if (value.routine.isEmpty && !value.editMode) {
                            value.enterEditMode();
                          }

                          // Present the bottom sheet for adding a new puttingRoutine.
                          bottomSheetScrollcontrolled(
                            context: context,
                            header: 'Add Routine Step',
                            height: 0.5,
                            content: [
                              const VerticalGap.medium(),
                              TextField(
                                controller: titleController,
                                decoration: const InputDecoration(
                                  labelText: 'Title',
                                ),
                              ),
                              const VerticalGap.medium(),
                              TextField(
                                controller: routineController,
                                decoration: const InputDecoration(
                                  labelText: 'Routine Step',
                                ),
                              ),
                              const VerticalGap.medium(),
                              AppButton.primary(
                                onPressed: () {
                                  value.addRoutineStep(
                                    Routine(
                                      title: titleController.text,
                                      routine: routineController.text,
                                    ),
                                  );
                                  titleController.clear();
                                  routineController.clear();
                                  FocusScope.of(
                                    context,
                                  ).requestFocus(FocusNode());
                                  showSuccessSnackbar(
                                    'Step added',
                                    'A new Step was added to your routine',
                                    context,
                                  );
                                },
                                label: 'Add Step',
                              ),
                              const VerticalGap.small(),
                              AppButton.ghost(
                                onPressed: () {
                                  Navigator.pop(context);
                                },
                                label: 'Close',
                              ),
                            ],
                          );
                        },
                        style: ButtonStyle(
                          backgroundColor: WidgetStateProperty.all(
                            context.appColors.success,
                          ),
                        ),
                        icon: Icon(Icons.add, color: context.appColors.surface),
                      ),
                    )
                  : value.editMode && value.routine.length == 5
                  ? Text(
                      'You can only add 5 steps to your routine',
                      style: context.appText.bodySmall.copyWith(
                        color: context.appColors.textPrimary.withValues(
                          alpha: 0.69,
                        ),
                      ),
                    )
                  : Container(),
            ],
          );
        },
      ),
    );
  }

  Row routineHeaderAndExplanation(BuildContext context) {
    return Row(
      children: [
        AppText.heading2('Your Putting Routine'),
        const HorizontalGap.small(),
        InkWell(
          onTap: () {
            showDefaultDialog(
              context: context,
              title: 'Putting Routine',
              content: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppText.body(
                      'What is a putting routine?',
                      fontWeight: FontWeight.bold,
                    ),
                    AppText.body(
                      'What goes through your mind before you take a putt?\n'
                      'How do you position yourself?\n'
                      'What are key steps that you follow every time you putt?\n\n'
                      'A putting routine is a series of steps you take before- and during your putt.',
                    ),
                    const VerticalGap.small(),
                    AppText.body(
                      'Write down your routine',
                      fontWeight: FontWeight.bold,
                    ),
                    AppText.body(
                      'dgputt is all about training disc golf putting.\n'
                      'To help you improve your putting consistency, you can write down your putting routine.\n'
                      'Add up to 5 steps to your routine and keep them in the order they are done.',
                    ),
                    const VerticalGap.small(),
                    AppText.body('Pro tip', fontWeight: FontWeight.bold),
                    AppText.body(
                      'Keep your Routine steps short, clear and most important: positive.\n'
                      'That means they should say what you SHOULD do, not what you SHOULDN\'nt do.\n'
                      'For example: "Hit the center of the chains" instead of "Don\'t miss low".',
                    ),
                  ],
                ),
              ),
              actions: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppButton.primary(
                      onPressed: () {
                        Navigator.of(context).pop();
                      },
                      label: 'Got it!',
                    ),
                  ],
                ),
              ],
            );
          },
          child: const Icon(Icons.info_outline, size: 16),
        ),
      ],
    );
  }

  ListTile routineListTile(int i, ProfileProvider value) {
    return ListTile(
      key: ValueKey(value.routine[i]),
      leading: CircleAvatar(
        backgroundColor: context.appColors.secondary,
        child: AppText.heading2(
          '${i + 1}',
          color: context.appColors.onSecondary,
        ),
      ),
      title: AppText.body(value.routine[i].title),
      subtitle: AppText.body(value.routine[i].routine),
      trailing: value.editMode
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  onPressed: () => value.deleteRoutineStep(i),
                  icon: const Icon(Icons.delete, color: kRedC),
                ),
                IconButton(
                  onPressed: () {
                    bottomSheetScrollcontrolled(
                      context: context,
                      header: 'Edit Routine Step',
                      height: 0.5,
                      content: [
                        const VerticalGap.medium(),
                        TextField(
                          controller: titleController
                            ..text = value.routine[i].title,
                          decoration: const InputDecoration(labelText: 'Title'),
                        ),
                        const VerticalGap.medium(),
                        TextField(
                          controller: routineController
                            ..text = value.routine[i].routine,
                          decoration: const InputDecoration(
                            labelText: 'Routine Step',
                          ),
                        ),
                        const VerticalGap.medium(),
                        AppButton.primary(
                          label: 'Save',
                          onPressed: () {
                            value.updateRoutineStep(
                              i,
                              Routine(
                                title: titleController.text,
                                routine: routineController.text,
                              ),
                            );
                            titleController.clear();
                            routineController.clear();
                            FocusScope.of(context).requestFocus(FocusNode());
                            Navigator.pop(context);
                          },
                        ),
                        const VerticalGap.medium(),
                        AppButton.ghost(
                          label: 'Cancel',
                          onPressed: () {
                            titleController.clear();
                            routineController.clear();
                            Navigator.pop(context);
                          },
                        ),
                      ],
                    );
                  },
                  icon: const Icon(Icons.edit),
                ),
              ],
            )
          : null,
    );
  }
}
