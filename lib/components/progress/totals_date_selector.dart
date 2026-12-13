import 'package:dgputt/design_system/app_button.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:dgputt/constants/constants.dart';
import 'package:dgputt/models/date_model.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class TotalsDateSelector extends StatelessWidget {
  final String level;
  final DateModel dateModel;
  final void Function(int year, int month, int day) onDateChanged;
  final Color? color;

  const TotalsDateSelector({
    super.key,
    required this.level,
    required this.dateModel,
    required this.onDateChanged,
    this.color,
  });

  void minusOne(BuildContext context) {
    final model = dateModel;
    if (level == 'year') {
      onDateChanged(model.year - 1, model.month, model.day);
    }
    if (level == 'month') {
      int month = model.month - 1;
      int year = model.year;
      if (month < 1) {
        month = 12;
        year--;
      }
      onDateChanged(year, month, model.day);
    }
    if (level == 'day') {
      int day = model.day - 1;
      int month = model.month;
      int year = model.year;
      if (day < 1) {
        final prevMonth = month - 1 < 1 ? 12 : month - 1;
        final prevYear = month - 1 < 1 ? year - 1 : year;
        day = DateTime(prevYear, prevMonth + 1, 0).day;
        month = prevMonth;
        year = prevYear;
      }
      onDateChanged(year, month, day);
    }
  }

  void plusOne(BuildContext context) {
    final model = dateModel;
    DateTime now = DateTime.now();
    if (level == 'year') {
      DateTime nextDate = DateTime(model.year + 1, model.month, model.day);
      if (nextDate.isAfter(now)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cannot select a future date.'),
            duration: Duration(seconds: 2),
          ),
        );
        return;
      }
      onDateChanged(model.year + 1, model.month, model.day);
    }
    if (level == 'month') {
      int month = model.month + 1;
      int year = model.year;
      if (month > 12) {
        month = 1;
        year++;
      }
      DateTime nextDate = DateTime(year, month, model.day);
      if (nextDate.isAfter(now)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cannot select a future date.'),
            duration: Duration(seconds: 2),
          ),
        );
        return;
      }
      onDateChanged(year, month, model.day);
    }
    if (level == 'day') {
      int day = model.day + 1;
      int month = model.month;
      int year = model.year;
      int daysInMonth = DateTime(year, month + 1, 0).day;
      if (day > daysInMonth) {
        day = 1;
        month = month + 1;
        if (month > 12) {
          month = 1;
          year = year + 1;
        }
      }
      DateTime nextDate = DateTime(year, month, day);
      if (nextDate.isAfter(now)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Cannot select a future date.'),
            duration: Duration(seconds: 2),
          ),
        );
        return;
      }
      onDateChanged(year, month, day);
    }
  }

  Future<void> _showDatePicker(BuildContext context) async {
    final model = dateModel;
    DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: DateTime(model.year, model.month, model.day),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return child!;
      },
    );
    if (pickedDate != null) {
      onDateChanged(pickedDate.year, pickedDate.month, pickedDate.day);
    }
  }

  void _showMonthPicker(BuildContext context) {
    final model = dateModel;
    int year = model.year, month = model.month;
    final int yearCount = DateTime.now().year - 2019;
    final int yearRows = (yearCount / 3).ceil();
    final double yearGridHeight = (yearRows * 40) + 18;

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            return AlertDialog(
              backgroundColor: context.appColors.surface,
              surfaceTintColor: context.appColors.surfaceMutedStrong,
              content: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: yearGridHeight,
                    width: context.appView.logicalWidth * 0.9,
                    child: GridView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(5),
                      shrinkWrap: true,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            childAspectRatio: 2,
                          ),
                      itemCount: yearCount,
                      itemBuilder: (BuildContext ctx, index) {
                        return TextButton(
                          style: TextButton.styleFrom(
                            backgroundColor: year == index + 2020
                                ? context.appColors.primary
                                : null,
                          ),
                          child: AppText.body(
                            '${index + 2020}',
                            fontWeight: FontWeight.bold,
                            color: year == index + 2020
                                ? context.appColors.onPrimary
                                : null,
                          ),
                          onPressed: () {
                            setState(() {
                              year = index + 2020;
                            });
                          },
                        );
                      },
                    ),
                  ),
                  const Divider(),
                  SizedBox(
                    height: 150,
                    width: context.appView.logicalWidth * 0.9,
                    child: GridView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(5),
                      shrinkWrap: true,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 4,
                            childAspectRatio: 1.4,
                          ),
                      itemCount: 12,
                      itemBuilder: (BuildContext ctx, index) {
                        return TextButton(
                          style: TextButton.styleFrom(
                            backgroundColor: month == index + 1
                                ? context.appColors.primary
                                : null,
                          ),
                          child: AppText.body(
                            DateFormat('MMM').format(DateTime(year, index + 1)),
                            fontWeight: FontWeight.bold,
                            color: month == index + 1
                                ? context.appColors.onPrimary
                                : null,
                          ),
                          onPressed: () {
                            setState(() {
                              month = index + 1;
                            });
                          },
                        );
                      },
                    ),
                  ),
                  const Divider(),
                  SizedBox(
                    height: 40,
                    width: context.appView.logicalWidth * 0.9,
                    child: TextButton.icon(
                      label: AppText.body(
                        'today'.toUpperCase(),
                        fontWeight: FontWeight.bold,
                      ),
                      icon: Icon(
                        Icons.restart_alt,
                        color: context.appColors.textPrimary,
                      ),
                      onPressed: () {
                        setState(() {
                          year = DateTime.now().year;
                          month = DateTime.now().month;
                        });
                      },
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      AppButton.text(
                        onPressed: () {
                          Navigator.of(context).pop();
                        },
                        label: 'Cancel',
                      ),
                      AppButton.text(
                        onPressed: () {
                          onDateChanged(year, month, 0);
                          Navigator.of(context).pop();
                        },
                        label: 'OK',
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // final cardColor = color ?? kPrimaryC;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        level != 'overall'
            ? IconButton(
                onPressed: () => minusOne(context),
                icon: Icon(Icons.adaptive.arrow_back, size: 12),
              )
            : Container(),
        InkWell(
          borderRadius: BorderRadius.circular(8),
          splashColor: level == 'day'
              ? context.appColors.success
              : level == 'month'
              ? kLightPurpleC
              : null,
          onTap: () async {
            await Future.delayed(const Duration(milliseconds: 300));
            if (!context.mounted) return;
            if (level == 'day') {
              _showDatePicker(context);
            }
            if (level == 'month') {
              _showMonthPicker(context);
            }
          },
          child: Text(
            level == 'overall'
                ? 'Overall'
                : level == 'year'
                ? dateModel.year.toString()
                : level == 'month'
                ? DateFormat(
                    'MMM, yyyy',
                  ).format(DateTime(dateModel.year, dateModel.month))
                : DateFormat('MMM d, yyyy').format(
                    DateTime(dateModel.year, dateModel.month, dateModel.day),
                  ),
            style: level == 'overall'
                ? context.appText.heading2
                : context.appText.body.copyWith(fontWeight: FontWeight.bold),
          ),
        ),
        level != 'overall'
            ? IconButton(
                onPressed: () => plusOne(context),
                icon: Icon(Icons.adaptive.arrow_forward, size: 12),
              )
            : Container(),
      ],
    );
  }
}
