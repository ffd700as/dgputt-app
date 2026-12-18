import 'package:dgputt/screens/progress/components/no_data_messages.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:syncfusion_flutter_charts/charts.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/providers/progress_provider.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class Tags extends StatefulWidget {
  const Tags({super.key});

  @override
  State<Tags> createState() => _TagsState();
}

class _TagsState extends State<Tags> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    final totalUserData = Provider.of<ProgressProvider>(context).totalUserData;
    if (totalUserData?['statsPerTag'] is Map) {
      Map<dynamic, dynamic> values =
          totalUserData?['statsPerTag'] as Map<dynamic, dynamic>;
      if (kDebugMode) {
        print(values.keys.cast<String>().toList());
      }
    } else {
      if (kDebugMode) {
        print('');
      }
    }
    super.build(context);
    return ListView(
      children: [
        const UnderDevelopmentMessage(),
        const VerticalGap.small(),
        //CompareTags(),
        TopTags(totalUserData: totalUserData),
        //TagCategoryPieChart(),
      ],
    );
  }
}

class CompareTags extends StatefulWidget {
  const CompareTags({super.key});

  @override
  State<CompareTags> createState() => _CompareTagsState();
}

class _CompareTagsState extends State<CompareTags> {
  @override
  Widget build(BuildContext context) {
    return Card(
      child: ExpansionTile(
        title: AppText.heading2('Compare Tags'),
        subtitle: AppText.bodySmall('Set two tags up against eachother'),
      ),
    );
  }
}

class TopTags extends StatelessWidget {
  final dynamic totalUserData;
  const TopTags({super.key, this.totalUserData});

  @override
  Widget build(BuildContext context) {
    List<BarData> chartData = [];

    if (totalUserData['statsPerTag'] is Map) {
      Map<dynamic, dynamic> tags = totalUserData['statsPerTag'];
      tags.forEach((tag, data) {
        if (data is Map && data['putts'] is int) {
          chartData.add(BarData(tag, data['putts']));
        }
        chartData.sort((a, b) => a.putts.compareTo(b.putts));
      });
    }

    return Card(
      child: ExpansionTile(
        title: AppText.heading2('Your Top Tags'),
        subtitle: AppText.bodySmall('By number of putts'),
        children: [
          SfCartesianChart(
            tooltipBehavior: TooltipBehavior(
              enable: true,
              decimalPlaces: 1,
              format: 'point.x: point.y',
            ),
            legend: const Legend(
              isVisible: true,
              position: LegendPosition.bottom,
            ),
            primaryXAxis: const CategoryAxis(),
            primaryYAxis: const NumericAxis(),
            series: <CartesianSeries>[
              BarSeries<BarData, String>(
                color: context.appColors.ctaPrimary.withValues(alpha: 0.69),
                legendItemText: 'Putts',
                name: 'putts',
                dataSource: chartData,
                xValueMapper: (BarData data, _) => data.tag,
                yValueMapper: (BarData data, _) => data.putts,
                borderRadius: const BorderRadius.only(
                  topRight: Radius.circular(4),
                  bottomRight: Radius.circular(4),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class BarData {
  final String tag;
  final int putts;

  BarData(this.tag, this.putts);
}

class TagCategoryPieChart extends StatelessWidget {
  const TagCategoryPieChart({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ExpansionTile(
        title: AppText.heading2('Your Top tags'),
        subtitle: AppText.bodySmall('By tag category'),
      ),
    );
  }
}
