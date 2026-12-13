import 'package:dgputt/constants/constants.dart';

import 'package:dgputt/services/data/db_service.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class GlobalTotals extends StatefulWidget {
  final dynamic globalData;
  final List dst;
  const GlobalTotals({super.key, this.globalData, required this.dst});

  @override
  State<GlobalTotals> createState() => _GlobalTotalsState();
}

class _GlobalTotalsState extends State<GlobalTotals>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ListView(
      children: [
        GlobalTotalsCard(
          level: 'overall',
          dst: widget.dst,
          globalData: widget.globalData,
          initialDay: 0,
          initialMonth: 0,
          initialYear: 0,
        ),
        GlobalTotalsCard(
          level: 'year',
          dst: widget.dst,
          globalData: widget.globalData,
          initialDay: 0,
          initialMonth: 0,
          initialYear: DateTime.now().year,
        ),
        GlobalTotalsCard(
          level: 'month',
          dst: widget.dst,
          globalData: widget.globalData,
          initialDay: 0,
          initialMonth: DateTime.now().month,
          initialYear: DateTime.now().year,
        ),
        GlobalTotalsCard(
          level: 'day',
          dst: widget.dst,
          globalData: widget.globalData,
          initialDay: DateTime.now().day,
          initialMonth: DateTime.now().month,
          initialYear: DateTime.now().year,
        ),
      ],
    );
  }
}

class GlobalTotalsCard extends StatefulWidget {
  final String level;
  final int initialYear, initialMonth, initialDay;
  final List dst;
  final dynamic globalData;

  const GlobalTotalsCard({
    super.key,
    required this.level,
    required this.initialYear,
    required this.initialMonth,
    required this.initialDay,
    required this.dst,
    this.globalData,
  });

  @override
  State<GlobalTotalsCard> createState() => _GlobalTotalsCardState();
}

class _GlobalTotalsCardState extends State<GlobalTotalsCard> {
  late DateModel dateModel;
  late DbService dbService;
  Map<String, dynamic>? data;
  ValueNotifier<bool> isExpanded = ValueNotifier(false);

  @override
  void initState() {
    super.initState();

    dateModel = DateModel(
      year: widget.initialYear,
      month: widget.initialMonth,
      day: widget.initialDay,
    );
  }

  void minusOne() {
    setState(() {
      if (widget.level == 'year') {
        dateModel.year--;
      }
      if (widget.level == 'month') {
        dateModel.month--;
        if (dateModel.month < 1) {
          dateModel.month = 12;
          dateModel.year--;
        }
      }
      if (widget.level == 'day') {
        dateModel.day--;
        if (dateModel.day < 1) {
          dateModel.day = DateTime(dateModel.year, dateModel.month, 0).day;
          minusOneMonth();
        }
      }
    });
  }

  void plusOne() {
    setState(() {
      if (widget.level == 'year') {
        dateModel.year++;
      }
      if (widget.level == 'month') {
        dateModel.month++;
        if (dateModel.month > 12) {
          dateModel.month = 1;
          dateModel.year++;
        }
      }
      if (widget.level == 'day') {
        dateModel.day++;
        if (dateModel.day > DateTime(dateModel.year, dateModel.month, 0).day) {
          dateModel.day = 1;
          plusOneMonth();
        }
      }
    });
  }

  void minusOneMonth() {
    dateModel.month--;
    if (dateModel.month < 1) {
      dateModel.month = 12;
      dateModel.year--;
    }
  }

  void plusOneMonth() {
    dateModel.month++;
    if (dateModel.month > 12) {
      dateModel.month = 1;
      dateModel.year++;
    }
  }

  dynamic getData(String type, {bool previousMonth = false}) {
    String year = dateModel.year.toString();
    String month = dateModel.month.toString();
    String day = dateModel.day.toString();

    if (previousMonth && month == '1') {
      year = (int.parse(year) - 1).toString();
      month = '12';
    } else if (previousMonth) {
      month = (int.parse(month) - 1).toString();
    }

    dynamic data;

    switch (widget.level) {
      case 'overall':
        data = widget.globalData[type];
        break;
      case 'year':
        data = widget.globalData[year]?[type];
        break;
      case 'month':
        data = widget.globalData[year]?[month]?[type];
        break;
      case 'day':
        data = widget.globalData[year]?[month]?[day]?[type];
        break;
      default:
        throw ArgumentError('Invalid level: ${widget.level}');
    }

    // If type is 'users', return the length of the array
    if (type == 'users' && data != null && data is List) {
      return data.length;
    }

    if (data == null) {
      if (type == 'hitsPerDst' || type == 'puttsPerDst') {
        return [];
      } else {
        return 0;
      }
    }

    return data;
  }

  String generatePath() {
    if (widget.level == 'overall') {
      return '';
    } else if (widget.level == 'year') {
      return dateModel.year.toString();
    } else if (widget.level == 'month') {
      return '${dateModel.year}/${dateModel.month}';
    } else if (widget.level == 'day') {
      return '${dateModel.year}/${dateModel.month}/${dateModel.day}';
    } else {
      throw ArgumentError('Invalid level: ${widget.level}');
    }
  }

  Future<void> _showDatePicker() async {
    DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: DateTime(dateModel.year, dateModel.month, dateModel.day),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return child!;
      },
    );

    if (pickedDate != null) {
      setDates(pickedDate.year, pickedDate.month, pickedDate.day);
    }
  }

  void setDates(int year, month, day) {
    setState(() {
      dateModel.year = year;
      dateModel.month = month;
      dateModel.day = day;
    });
  }

  void _showMonthPicker(BuildContext context) {
    int year = dateModel.year, month = dateModel.month;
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
              surfaceTintColor: context.appColors.primary.withValues(
                alpha: 0.1,
              ),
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
                      TextButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                        },
                        child: Text(
                          'Cancel',
                          style: TextStyle(color: context.appColors.secondary),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          setDates(year, month, 0);
                          Navigator.of(context).pop();
                        },
                        child: Text(
                          'OK',
                          style: TextStyle(color: context.appColors.secondary),
                        ),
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
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
      margin: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: widget.level == 'overall'
            ? context.appColors.primary.withValues(alpha: 0.1)
            : widget.level == 'year'
            ? context.appColors.secondary.withValues(alpha: 0.1)
            : widget.level == 'month'
            ? kLightPurpleC.withValues(alpha: 0.1)
            : context.appColors.successMuted,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Text(
            widget.level == 'overall'
                ? ''
                : widget.level == 'day'
                ? 'Dagleg'
                : widget.level == 'month'
                ? 'Månadleg'
                : 'Årleg',
            style: widget.level == 'overall'
                ? const TextStyle(fontSize: 0)
                : context.appText.body.copyWith(fontWeight: FontWeight.bold),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              widget.level != 'overall'
                  ? IconButton(
                      onPressed: minusOne,
                      icon: Icon(Icons.adaptive.arrow_back, size: 12),
                    )
                  : Container(),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                splashColor: widget.level == 'day'
                    ? context.appColors.success
                    : widget.level == 'month'
                    ? kLightPurpleC
                    : null,
                onTap: () async {
                  await Future.delayed(const Duration(milliseconds: 300));
                  if (widget.level == 'day') {
                    _showDatePicker();
                  }
                  if (widget.level == 'month') {
                    if (context.mounted) {
                      _showMonthPicker(context);
                    }
                  }
                },
                child: Text(
                  widget.level == 'overall'
                      ? 'Samla'
                      : widget.level == 'year'
                      ? dateModel.year.toString()
                      : widget.level == 'month'
                      ? DateFormat(
                          'MMM, yyyy',
                        ).format(DateTime(dateModel.year, dateModel.month))
                      : DateFormat('MMM d, yyyy').format(
                          DateTime(
                            dateModel.year,
                            dateModel.month,
                            dateModel.day,
                          ),
                        ),
                  style: widget.level == 'overall'
                      ? context.appText.heading2
                      : context.appText.body.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                ),
              ),
              widget.level != 'overall'
                  ? IconButton(
                      onPressed: plusOne,
                      icon: Icon(Icons.adaptive.arrow_forward, size: 12),
                    )
                  : Container(),
            ],
          ),
          Card(
            elevation: 0,
            child: ListTile(
              leading: const SizedBox(),
              title: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TotalsCardTitleData(
                    data: getData('putts'),
                    subtitle: 'puttar',
                  ),
                  TotalsCardTitleData(
                    data: getData('users'),
                    subtitle: 'brukarar',
                  ),
                  TotalsCardTitleData(
                    data: getData('rounds'),
                    subtitle: 'rundar',
                  ),
                ],
              ),
              trailing: const SizedBox(),
            ),
          ),
        ],
      ),
    );
  }
}

class DateModel {
  int year;
  int month;
  int day;

  DateModel({required this.year, required this.month, required this.day});
}

class TotalsCardTitleDataC1x extends StatelessWidget {
  final Future<dynamic>? future;
  final dynamic data;
  final String subtitle;

  const TotalsCardTitleDataC1x({
    super.key,
    this.future,
    required this.data,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 60,
      child: Column(
        children: <Widget>[
          if (future != null)
            SizedBox(
              height: 25,
              child: FutureBuilder(
                future: future,
                builder: (BuildContext context, AsyncSnapshot snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const CircularProgressIndicator.adaptive();
                  }
                  if (snapshot.hasData) {
                    return AppText.body(
                      snapshot.data.toString(),
                      fontWeight: FontWeight.bold,
                    );
                  }
                  return AppText.body('-', fontWeight: FontWeight.bold);
                },
              ),
            )
          else
            AppText.body(data.toString(), fontWeight: FontWeight.bold),
          AppText.label(subtitle.toUpperCase()),
        ],
      ),
    );
  }
}

class TotalsCardTitleData extends StatefulWidget {
  final dynamic data;
  final String subtitle;

  const TotalsCardTitleData({
    super.key,
    required this.data,
    required this.subtitle,
  });

  @override
  TotalsCardTitleDataState createState() => TotalsCardTitleDataState();
}

class TotalsCardTitleDataState extends State<TotalsCardTitleData>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<int> _animation;
  late int _data;

  @override
  void initState() {
    super.initState();

    _data = _getDataAsInt(widget.data);

    _animationController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );

    _setupAnimation(_data, _data);
  }

  int _getDataAsInt(dynamic data) {
    if (data is List) {
      return data.isEmpty ? 0 : int.parse(data.join());
    } else {
      return int.tryParse(data.toString()) ?? 0;
    }
  }

  void _setupAnimation(int start, int end) {
    _animation = IntTween(begin: start, end: end).animate(_animationController)
      ..addListener(() {
        setState(() {});
      });

    _animationController.reset();
    _animationController.forward();
  }

  @override
  void didUpdateWidget(TotalsCardTitleData oldWidget) {
    super.didUpdateWidget(oldWidget);

    int newData = _getDataAsInt(widget.data);
    if (_data != newData) {
      _animation.removeListener(() {
        setState(() {});
      });

      _setupAnimation(_data, newData);

      _data = newData;
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 60,
      child: Column(
        children: <Widget>[
          SizedBox(
            height: 25,
            child: FittedBox(
              child: AppText.body(
                NumberFormat(
                  "#,###",
                  "en_US",
                ).format(_animation.value).replaceAll(",", " "),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          AppText.label(widget.subtitle.toUpperCase()),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }
}
