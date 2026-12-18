import 'package:material_ui/material_ui.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/components/success_snackbar.dart';
import 'package:dgputt/models/goal.dart';
import 'package:dgputt/screens/progress/components/goals_helpers.dart';
import 'package:dgputt/screens/progress/components/goal_progress_bar.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/providers/progress_provider.dart';
// import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class OngoingGoal extends StatefulWidget {
  final String type;
  final int animationDuration;
  const OngoingGoal({
    super.key,
    required this.type,
    required this.animationDuration,
    // The following are now ignored, but kept for compatibility with parent call.
    totalUserData,
    uid,
    dst,
  });

  @override
  OngoingGoalState createState() => OngoingGoalState();
}

class OngoingGoalState extends State<OngoingGoal>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  TextEditingController controller = TextEditingController();
  FocusNode textFormFieldFocusNode = FocusNode();

  bool editGoal = false;
  bool isLoading = false;

  String day = DateTime.now().day.toString();
  String month = DateTime.now().month.toString();
  String year = DateTime.now().year.toString();

  late Map goals;
  late int dayGoal;
  late int monthGoal;
  late int jylyPbGoal;
  late int dayPutts;
  late int monthPutts;
  late int jylyPb;

  late final DatabaseReference dbRef;

  @override
  void initState() {
    super.initState();
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final totalUserData = Provider.of<ProgressProvider>(
      context,
      listen: false,
    ).totalUserData;
    dbRef = FirebaseDatabase.instance
        .ref('_totalStats')
        .child('user')
        .child(uid)
        .child('goals');

    // Initialize the goals from totalUserData
    goals = (totalUserData?['goals'] as Map?) ?? {};

    dbRef.onValue.listen((DatabaseEvent event) {
      if (mounted) {
        setState(() {
          goals = (event.snapshot.value as Map?) ?? {};
          dayGoal = getGoal(goals, 'day');
          monthGoal = getGoal(goals, 'month');
          jylyPbGoal = getGoal(goals, 'jyly');
        });
      }
    });

    dayGoal = getGoal(goals, 'day');
    monthGoal = getGoal(goals, 'month');
    jylyPbGoal = getGoal(goals, 'jyly');

    dayPutts = getDayPutts(totalUserData ?? {}, year, month, day);
    monthPutts = getMonthPutts(totalUserData ?? {}, year, month);
    jylyPb = getJylyMonthPb(totalUserData ?? {}, year, month);

    _controller =
        AnimationController(
          vsync: this,
          duration: Duration(milliseconds: widget.animationDuration),
        )..addListener(() {
          setState(() {});
        });
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> addGoal(Map<String, dynamic> newGoal, String type) async {
    try {
      await dbRef.child(type).set(newGoal);

      if (!mounted) return;
      showSuccessSnackbar(
        'Success',
        'Your Goal is added. Now reach it!',
        context,
      );
    } catch (e) {
      showErrorSnackbar('An error occurred', 'Error: $e', context);
    }
  }

  Widget listHeader(String type) {
    if (widget.type == 'day') {
      return AppText.body('Putts today', fontWeight: FontWeight.bold);
    }
    if (widget.type == 'month') {
      return AppText.body('Putts this month', fontWeight: FontWeight.bold);
    }
    return AppText.body(
      'JYLY highscore this month',
      fontWeight: FontWeight.bold,
    );
  }

  double percentFinished() {
    if (widget.type == 'day') {
      return dayGoal == 0 ? 0 : dayPutts / dayGoal;
    }
    if (widget.type == 'month') {
      return monthGoal == 0 ? 0 : monthPutts / monthGoal;
    }
    return jylyPbGoal == 0 ? 0 : jylyPb / jylyPbGoal;
  }

  @override
  Widget build(BuildContext context) {
    double containerWidth = context.appView.logicalWidth * 0.9;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8.0),
              child: listHeader(widget.type),
            ),
            typeExists(widget.type, goals)
                ? IconButton(
                    onPressed: () {
                      setState(() {
                        editGoal = !editGoal;
                      });
                      textFormFieldFocusNode.requestFocus();
                    },
                    icon: Icon(
                      editGoal ? Icons.edit_off : Icons.edit,
                      size: 16,
                    ),
                  )
                : const SizedBox.shrink(),
          ],
        ),
        Container(
          height: 80,
          width: containerWidth,
          decoration: BoxDecoration(
            color: context.appColors.surface,
            borderRadius: BorderRadius.circular(8),
          ),
          child: typeExists(widget.type, goals) && editGoal == false
              ? GoalProgressBar(
                  percent: percentFinished(),
                  containerWidth: containerWidth,
                  valueText:
                      ((widget.type == 'day'
                              ? dayPutts
                              : widget.type == 'month'
                              ? monthPutts
                              : jylyPb) <
                          getGoal(goals, widget.type))
                      ? (widget.type == 'day'
                            ? dayPutts.toString()
                            : widget.type == 'month'
                            ? monthPutts.toString()
                            : jylyPb.toString())
                      : '${widget.type == 'day'
                            ? dayPutts
                            : widget.type == 'month'
                            ? monthPutts
                            : jylyPb} ✅',
                  barColor: context.appColors.success.withValues(
                    alpha: percentFinished() < .2
                        ? .2
                        : percentFinished() >= .2 && percentFinished() < 1
                        ? percentFinished()
                        : 1,
                  ),
                  textStyle: percentFinished() >= .7
                      ? context.appText.heading2.copyWith(
                          color: context.appColors.onSecondary,
                        )
                      : context.appText.heading2,
                  endLabel: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '${getGoal(goals, widget.type)}',
                        style: percentFinished() >= .98
                            ? context.appText.heading2.copyWith(
                                color: context.appColors.onSecondary,
                              )
                            : context.appText.heading2,
                      ),
                      Text(
                        'goal'.toUpperCase(),
                        style: percentFinished() >= .98
                            ? context.appText.label.copyWith(
                                color: context.appColors.onSecondary,
                              )
                            : context.appText.label,
                      ),
                    ],
                  ),
                  duration: Duration(milliseconds: widget.animationDuration),
                )
              : Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      SizedBox(
                        width: context.appView.logicalWidth * 0.6,
                        child: TextFormField(
                          controller: controller,
                          focusNode: textFormFieldFocusNode,
                          maxLength: 5,
                          style: context.appText.heading2,
                          textAlign: TextAlign.center,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            hintText: editGoal && widget.type == 'day'
                                ? dayGoal.toString()
                                : editGoal && widget.type == 'month'
                                ? monthGoal.toString()
                                : editGoal && widget.type == 'jyly'
                                ? jylyPbGoal.toString()
                                : '',
                            hintStyle: context.appText.heading2.copyWith(
                              color: Colors.grey,
                            ),
                            counterText: "",
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () async {
                          if (controller.text.isEmpty) {
                            showErrorSnackbar(
                              'Error',
                              'Please provide a goal',
                              context,
                            );
                            return;
                          }
                          setState(() {
                            isLoading = true;
                          });
                          Goal newGoal = Goal(goal: int.parse(controller.text));

                          await addGoal(newGoal.toJson(), widget.type);

                          controller.clear();
                          setState(() {
                            isLoading = false;
                            if (editGoal) {
                              editGoal = false;
                            }
                          });
                        },
                        style: TextButton.styleFrom(
                          backgroundColor: context.appColors.secondary,
                        ),
                        child: isLoading
                            ? const CircularProgressIndicator.adaptive()
                            : AppText.bodySmall(
                                editGoal ? 'Update Goal' : 'Set Goal',
                                fontWeight: FontWeight.bold,
                                color: context.appColors.onSecondary,
                              ),
                      ),
                    ],
                  ),
                ),
        ),
        const VerticalGap.small(),
      ],
    );
  }
}
