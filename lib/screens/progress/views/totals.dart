import 'package:dgputt/components/default_dialog.dart';
import 'package:dgputt/constants/constants.dart';
//import 'package:dgputt/models/hit_putt_data.dart';
import 'package:dgputt/models/date_model.dart';
// import 'package:dgputt/screens/progress/components/filter_buttons.dart';
import 'package:dgputt/services/data/db_service.dart';
// import 'package:dgputt/theme/size_config.dart';
import 'package:dgputt/utils/futures.dart';
import 'package:dgputt/utils/string_extensions.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
// import 'package:syncfusion_flutter_charts/charts.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/providers/progress_provider.dart';
import 'package:dgputt/providers/progress_totals_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:dgputt/components/progress/recap_links.dart';
import 'package:dgputt/components/progress/putts_hits_graph_table.dart';
import 'package:dgputt/services/data/totals_chart_helper.dart';
import 'package:dgputt/components/progress/totals_date_selector.dart';
// import 'package:syncfusion_flutter_charts/charts.dart';
import 'package:dgputt/components/progress/progress_over_time_graph.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';

class Totals extends StatefulWidget {
  const Totals({super.key});

  @override
  State<Totals> createState() => _TotalsState();
}

class _TotalsState extends State<Totals> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final dst = Provider.of<SettingsProvider>(context).dst;
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final totalUserData = Provider.of<ProgressProvider>(context).totalUserData;

    if (totalUserData == null) {
      return const Center(child: CircularProgressIndicator.adaptive());
    }
    if (totalUserData.isEmpty) {
      return const Center(child: Text('No stats found yet!'));
    }

    // This is the main widget that builds the totals view
    // It uses ChangeNotifierProvider to provide the ProgressTotalsCardProvider
    // for each TotalsCard, which will handle the logic for fetching and displaying totals data

    return ListView(
      children: [
        const RecapLinks(),
        ChangeNotifierProvider<ProgressTotalsCardProvider>(
          create: (_) => ProgressTotalsCardProvider(
            level: 'overall',
            dateModel: DateModel(year: 0, month: 0, day: 0),
            totalsDataProvider: Provider.of<ProgressProvider>(
              context,
              listen: false,
            ),
          ),
          child: TotalsCard(
            level: 'overall',
            dst: dst,
            uid: uid,
            initialDay: 0,
            initialMonth: 0,
            initialYear: 0,
          ),
        ),
        ChangeNotifierProvider<ProgressTotalsCardProvider>(
          create: (_) => ProgressTotalsCardProvider(
            level: 'year',
            dateModel: DateModel(year: DateTime.now().year, month: 0, day: 0),
            totalsDataProvider: Provider.of<ProgressProvider>(
              context,
              listen: false,
            ),
          ),
          child: TotalsCard(
            level: 'year',
            dst: dst,
            uid: uid,
            initialDay: 0,
            initialMonth: 0,
            initialYear: DateTime.now().year,
          ),
        ),
        ChangeNotifierProvider<ProgressTotalsCardProvider>(
          create: (_) => ProgressTotalsCardProvider(
            level: 'month',
            dateModel: DateModel(
              year: DateTime.now().year,
              month: DateTime.now().month,
              day: 0,
            ),
            totalsDataProvider: Provider.of<ProgressProvider>(
              context,
              listen: false,
            ),
          ),
          child: TotalsCard(
            level: 'month',
            dst: dst,
            uid: uid,
            initialDay: 0,
            initialMonth: DateTime.now().month,
            initialYear: DateTime.now().year,
          ),
        ),
        ChangeNotifierProvider<ProgressTotalsCardProvider>(
          create: (_) => ProgressTotalsCardProvider(
            level: 'day',
            dateModel: DateModel(
              year: DateTime.now().year,
              month: DateTime.now().month,
              day: DateTime.now().day,
            ),
            totalsDataProvider: Provider.of<ProgressProvider>(
              context,
              listen: false,
            ),
          ),
          child: TotalsCard(
            level: 'day',
            dst: dst,
            uid: uid,
            initialDay: DateTime.now().day,
            initialMonth: DateTime.now().month,
            initialYear: DateTime.now().year,
          ),
        ),
      ],
    );
  }
}

class TotalsCard extends StatefulWidget {
  final String level;
  final int initialYear, initialMonth, initialDay;
  // dst and uid are not required in constructor anymore, but kept for typing
  final List dst;
  final String uid;

  const TotalsCard({
    super.key,
    required this.level,
    required this.initialYear,
    required this.initialMonth,
    required this.initialDay,
    required this.dst,
    required this.uid,
  });

  @override
  State<TotalsCard> createState() => _TotalsCardState();
}

class _TotalsCardState extends State<TotalsCard> {
  late DbService dbService;
  Map<String, dynamic>? data;
  ValueNotifier<bool> isCircle1 = ValueNotifier(true);
  late ValueNotifier<bool> isGraphView;
  ValueNotifier<bool> isExpanded = ValueNotifier(false);

  @override
  void initState() {
    super.initState();
    // isGraphView will be initialized in build based on provider
  }

  @override
  Widget build(BuildContext context) {
    final dst = Provider.of<SettingsProvider>(context).dst;
    final totalsState = context.watch<ProgressTotalsCardProvider>();
    Color cardColor = widget.level == 'overall'
        ? context.appColors.primary
        : widget.level == 'year'
        ? context.appColors.secondary
        : widget.level == 'month'
        ? kLightPurpleC
        : context.appColors.success;
    final totalsDefaultView = Provider.of<ProgressProvider>(context)
        .totalsDefaultView;
    // Memoize data lookups for this build
    final hitsPerDst = totalsState.getData('hitsPerDst');
    final puttsPerDst = totalsState.getData('puttsPerDst');
    final hits = totalsState.getData('hits');
    final putts = totalsState.getData('putts');
    final rounds = totalsState.getData('rounds');
    isGraphView = ValueNotifier(totalsDefaultView == 'graph');
    // Determine lineSeriesName and compareLineSeriesName for PuttsHitsComparisonGraph
    String lineSeriesName = '';
    String compareLineSeriesName = '';
    if (widget.level == 'year') {
      // current year and previous year
      lineSeriesName = '${totalsState.dateModel.year}%';
      compareLineSeriesName = '${totalsState.dateModel.year - 1}%';
    } else if (widget.level == 'month') {
      // current month name compared with the previous 3 months combined
      int curMonth = totalsState.dateModel.month;
      String curMonthName = DateFormat.MMMM().format(DateTime(0, curMonth));
      lineSeriesName = '$curMonthName%';
      compareLineSeriesName = 'last $monthlyCompareWindow months%';
    } else if (widget.level == 'day') {
      // the day compared with the 3 months before its own combined, or with
      // earlier in its own month when those are empty
      final date = totalsState.dateModel;
      final day = DateTime(date.year, date.month, date.day);
      lineSeriesName = 'daily%';
      compareLineSeriesName =
          dayBaseline(
            Provider.of<ProgressProvider>(context).totalUserData,
            day,
          ).isThisMonth
          ? 'earlier in ${DateFormat.MMMM().format(day)}%'
          : 'last $monthlyCompareWindow months%';
    } else {
      // fallback for 'overall' or other
      lineSeriesName = '${widget.level}%';
      compareLineSeriesName = 'previous ${widget.level}%';
    }
    // Build the card as before, but after PuttsHitsComparisonGraph, add a progress graph for overall/year
    List<Widget> expansionChildren = [
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AppText.body('C1 stats', fontWeight: FontWeight.bold),
          const HorizontalGap.small(),
          InkWell(
            onTap: () {
              showDefaultDialog(
                context: context,
                title: 'C1 Stats',
                content: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppText.bodySmall('C1 Core: ', fontWeight: FontWeight.bold),
                    AppText.bodySmall(
                      'C1 Core is your average hits from ${widget.dst[1]}, ${widget.dst[2]}, and ${widget.dst[3]}.',
                    ),
                    const VerticalGap.small(),
                    AppText.bodySmall('C1 Edge: ', fontWeight: FontWeight.bold),
                    AppText.bodySmall(
                      'C1 Edge is your average hits from ${widget.dst[4]}, ${widget.dst[5]}, and ${widget.dst[6]}.',
                    ),
                    const VerticalGap.small(),
                    AppText.bodySmall(
                      'Circle 1X Putting (C1X)',
                      fontWeight: FontWeight.bold,
                    ),
                    AppText.bodySmall(
                      'Circle 1 putts eXcluding Tap Ins, as introdused by Udisc. This includes all putts from 3.3m-10m (11-33ft). At dgputt we calculate your C1X score based on your putts from 4m to 10m (13-33ft).',
                    ),
                    const VerticalGap.small(),
                    AppText.bodySmall(
                      'Please Note: ',
                      fontWeight: FontWeight.bold,
                    ),
                    AppText.bodySmall(
                      'For each of the scores above to be calculated, you will need putts from all relevant distances.\n'
                      'If you for example dont have any putts from ${widget.dst[2]}, the C1 Core score will be 0.0.',
                    ),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                    },
                    child: Text(
                      'Got it!',
                      style: context.appText.body
                          .copyWith(fontWeight: FontWeight.bold)
                          .copyWith(color: context.appColors.secondary),
                    ),
                  ),
                ],
              );
            },
            child: const Icon(Icons.info_outline, size: 16),
          ),
        ],
      ),
      Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: cardColor.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TotalsCardTitleData(
                  data: c1CoreScore(hitsPerDst, puttsPerDst),
                  subtitle: 'c1 core',
                  dst: dst,
                  height: 20,
                ),
                TotalsCardTitleData(
                  data: c1EdgeScore(hitsPerDst, puttsPerDst),
                  subtitle: 'c1 edge',
                  dst: dst,
                  height: 20,
                ),
                TotalsCardTitleData(
                  data: c1xScore(hitsPerDst, puttsPerDst),
                  subtitle: 'c1x',
                  dst: dst,
                  height: 20,
                ),
              ],
            ),
          ],
        ),
      ),
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AppText.body('Weighted- and 90% dst', fontWeight: FontWeight.bold),
          const HorizontalGap.small(),
          InkWell(
            onTap: () {
              showDefaultDialog(
                context: context,
                title: 'Weighted- and 90% dst',
                content: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppText.bodySmall(
                      'Weighted distance: ',
                      fontWeight: FontWeight.bold,
                    ),
                    AppText.bodySmall(
                      'Weighted distance is the average distance of your C1 putts.',
                    ),
                    const VerticalGap.small(),
                    AppText.bodySmall(
                      '90% distance: ',
                      fontWeight: FontWeight.bold,
                    ),
                    AppText.bodySmall(
                      '90% distance is the C1 distance where you hit 90% of your putts.',
                    ),
                    const VerticalGap.small(),
                    AppText.bodySmall('Pro tip: ', fontWeight: FontWeight.bold),
                    AppText.bodySmall(
                      'The majority of your training putts should be from your 90% distance.\n\n'
                      'You should strive to keep your 90% distance as close to your weighted distance as possible.',
                    ),
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                    },
                    child: Text(
                      'Got it!',
                      style: context.appText.body
                          .copyWith(fontWeight: FontWeight.bold)
                          .copyWith(color: context.appColors.secondary),
                    ),
                  ),
                ],
              );
            },
            child: const Icon(Icons.info_outline, size: 16),
          ),
        ],
      ),
      Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: cardColor.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                TotalsCardTitleData(
                  data: weightedDst(puttsPerDst, dst.contains('16ft')),
                  subtitle: 'weighted dst',
                  dst: dst,
                  height: 20,
                ),
                TotalsCardTitleData(
                  data: nineteePercentDst(
                    hitsPerDst,
                    puttsPerDst,
                    dst.contains('16ft'),
                  ),
                  subtitle: '90% dst',
                  dst: dst,
                  height: 20,
                ),
              ],
            ),
          ],
        ),
      ),
      const VerticalGap.small(),
      AppText.body(
        'Putts and Percent Hits per dst',
        fontWeight: FontWeight.bold,
      ),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 8.0),
        child: widget.level == 'overall'
            ? PuttsHitsComparisonGraph(
                data: totalsState.generateChartData(dst),
                primaryColor: context.appColors.secondary,
                lineSeriesName: lineSeriesName,
              )
            : PuttsHitsComparisonGraph(
                data: totalsState.generateChartData(dst),
                compareData: totalsState.generateChartData(dst, previous: true),
                primaryColor: context.appColors.secondary,
                lineSeriesName: lineSeriesName,
                compareLineSeriesName: compareLineSeriesName,
              ),
      ),
    ];

    // Insert progress graphs for 'overall' and 'year' after PuttsHitsComparisonGraph
    // For 'overall' and 'year', add the progress graph (and for 'year', also the TotalsDateSelector after the graph)
    if (widget.level == 'overall') {
      final yearlyStats = totalsState.generateYearlyStats(dst);
      expansionChildren.add(
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 8.0),
          child: Column(
            children: [
              AppText.body('Yearly Progress', fontWeight: FontWeight.bold),
              SimpleProgressGraph(
                dataSource: yearlyStats,
                xKey: 'year',
                columnYKey: 'putts',
                columnColor: context.appColors.secondary,
                columnName: 'Putts',
                lines: [
                  LineSeriesSpec(
                    yKey: 'c1core',
                    color: context.appColors.secondary,
                    name: 'C1 Core',
                  ),
                  LineSeriesSpec(
                    yKey: 'c1edge',
                    color: kLightPurpleC,
                    name: 'C1 Edge',
                  ),
                  LineSeriesSpec(
                    yKey: 'c1x',
                    color: context.appColors.success,
                    name: 'C1X',
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    } else if (widget.level == 'year') {
      final monthlyStats = totalsState.generateMonthlyStats(
        dst,
        totalsState.dateModel.year,
      );
      expansionChildren.add(
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 8.0),
          child: Column(
            children: [
              AppText.body(
                'Monthly Progress (${totalsState.dateModel.year})',
                fontWeight: FontWeight.bold,
              ),
              SimpleProgressGraph(
                dataSource: monthlyStats,
                xKey: 'month',
                columnYKey: 'putts',
                columnColor: context.appColors.secondary,
                columnName: 'Putts',
                monthLetterLabel: true,
                lines: [
                  LineSeriesSpec(
                    yKey: 'c1core',
                    color: context.appColors.secondary,
                    name: 'C1 Core',
                  ),
                  LineSeriesSpec(
                    yKey: 'c1edge',
                    color: kLightPurpleC,
                    name: 'C1 Edge',
                  ),
                  LineSeriesSpec(
                    yKey: 'c1x',
                    color: context.appColors.success,
                    name: 'C1X',
                  ),
                ],
              ),
            ],
          ),
        ),
      );
      // Add TotalsDateSelector for year level after the graph (leave unchanged)
      expansionChildren.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 0.0),
          child: TotalsDateSelector(
            level: 'year',
            dateModel: totalsState.dateModel,
            onDateChanged: (year, month, day) {
              totalsState.setDateModel(
                DateModel(year: year, month: month, day: day),
              );
            },
            color: cardColor,
          ),
        ),
      );
    }
    // For 'month' and 'day', add TotalsDateSelector at the end (inside Padding), and do not add progress graph
    if (widget.level == 'month' || widget.level == 'day') {
      expansionChildren.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 0.0),
          child: TotalsDateSelector(
            level: widget.level,
            dateModel: totalsState.dateModel,
            onDateChanged: (year, month, day) {
              totalsState.setDateModel(
                DateModel(year: year, month: month, day: day),
              );
            },
            color: cardColor,
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
      margin: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: cardColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Text(
            widget.level == 'overall'
                ? ''
                : widget.level == 'day'
                ? 'Daily'
                : '${widget.level.capitalize}ly',
            style: widget.level == 'overall'
                ? const TextStyle(fontSize: 0)
                : context.appText.body.copyWith(fontWeight: FontWeight.bold),
          ),
          TotalsDateSelector(
            level: widget.level,
            dateModel: totalsState.dateModel,
            onDateChanged: (year, month, day) {
              totalsState.setDateModel(
                DateModel(year: year, month: month, day: day),
              );
            },
            color: cardColor,
          ),
          Card(
            child: ValueListenableBuilder<bool>(
              valueListenable: isExpanded,
              builder: ((context, value, child) {
                return ExpansionTile(
                  shape: ShapeBorder.lerp(
                    RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: BorderSide(color: cardColor, width: 2),
                    ),
                    RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: BorderSide(color: cardColor, width: 2),
                    ),
                    1,
                  ),
                  onExpansionChanged: (bool expanding) {
                    isExpanded.value = expanding;
                  },
                  initiallyExpanded: value,
                  leading: const SizedBox(),
                  title: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TotalsCardTitleData(
                        data: rounds,
                        subtitle: 'rounds',
                        dst: dst,
                        height: 24,
                      ),
                      TotalsCardTitleData(
                        data: putts,
                        subtitle: 'putts',
                        dst: dst,
                        height: 24,
                      ),
                      TotalsCardTitleData(
                        data: putts == 0 ? 0.0 : hits / putts * 100,
                        subtitle: 'hits',
                        dst: dst,
                        height: 24,
                      ),
                    ],
                  ),
                  iconColor: cardColor,
                  children: expansionChildren,
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}

class TotalsCardTitleData extends StatefulWidget {
  final dynamic data;
  final String subtitle;
  final List dst;
  final double height;

  const TotalsCardTitleData({
    super.key,
    required this.data,
    required this.subtitle,
    required this.dst,
    required this.height,
  });

  @override
  TotalsCardTitleDataState createState() => TotalsCardTitleDataState();
}

class TotalsCardTitleDataState extends State<TotalsCardTitleData>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _animation; // Use double for the animation
  late double _data; // Use double to store the data

  @override
  void initState() {
    super.initState();

    _data = _getDataAsDouble(widget.data); // Process data as double

    _animationController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );

    _setupAnimation(_data, _data);
  }

  double _getDataAsDouble(dynamic data) {
    if (data == null) {
      return double.nan;
    }
    if (data is double) {
      return data;
    } else if (data is int) {
      return data.toDouble();
    } else if (data is String) {
      final d = double.tryParse(data);
      return d ?? double.nan;
    } else {
      return double.nan;
    }
  }

  void _setupAnimation(double start, double end) {
    _animation =
        Tween<double>(begin: start, end: end).animate(_animationController)
          ..addListener(() {
            setState(() {});
          });

    _animationController.reset();
    _animationController.forward();
  }

  @override
  void didUpdateWidget(TotalsCardTitleData oldWidget) {
    super.didUpdateWidget(oldWidget);

    double newData = _getDataAsDouble(widget.data);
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
    // Determine the display format based on the subtitle.
    String displayText;
    if (_animation.value.isNaN) {
      displayText = "-";
    } else if (widget.subtitle.contains('hits') ||
        widget.subtitle.contains('c1')) {
      displayText = "${_animation.value.toStringAsFixed(0)}%";
    } else if (widget.subtitle.contains('dst')) {
      if (widget.dst.contains('16ft')) {
        displayText = "${_animation.value.toStringAsFixed(0)}ft";
      } else {
        displayText = "${_animation.value.toStringAsFixed(1)}m";
      }
    } else {
      // Use NumberFormat for 'putts' and 'rounds'.
      displayText = NumberFormat(
        "#,###",
        "en_US",
      ).format(_animation.value.toInt()).replaceAll(",", " ");
    }

    return SizedBox(
      width: 60,
      child: Column(
        children: <Widget>[
          SizedBox(
            height: widget.height,
            child: FittedBox(
              child: AppText.bodySmall(
                displayText,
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
