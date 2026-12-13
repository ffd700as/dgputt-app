import 'package:dgputt/screens/league/views/league/views/your_rounds/components/all_rounds/all_rounds_table.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:dgputt/design_system/app_text.dart';

class AllRoundsCard extends StatelessWidget {
  const AllRoundsCard({
    super.key,
    required this.round,
    required this.loc,
    required this.hits,
    required this.avgHitsPercentage,
    required this.hitsPerDst,
    required this.dst,
    this.isStations = false,
    this.hitsPerSeq = const [],
    this.puttsPerSeq = const [],
    this.stationNames,
  });

  final Map<String, dynamic> round;
  final String loc;
  final int hits;
  final double avgHitsPercentage;
  final List hitsPerDst;
  final List<String> dst;
  final bool isStations;
  final List<int> hitsPerSeq;
  final List<int> puttsPerSeq;
  final List<String>? stationNames;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(2.0),
      child: Card(
        elevation: 0.5,
        margin: const EdgeInsets.all(0),
        child: ExpansionTile(
          title: AppText.body(round['title'], fontWeight: FontWeight.bold),
          subtitle: AppText.bodySmall(
            loc.endsWith('US')
                ? DateFormat(
                    'E MMM d, ',
                  ).add_jm().format(DateTime.parse(round['date']))
                : DateFormat(
                    'dd.MMM HH:mm',
                  ).format(DateTime.parse(round['date'])),
          ),
          trailing: SizedBox(
            width: 100,
            child: Row(
              children: [
                SizedBox(
                  width: 50,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AppText.body(
                        hits.toString(),
                        fontWeight: FontWeight.bold,
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: AppText.label(
                          'SCORE',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  alignment: Alignment.centerRight,
                  width: 40,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AppText.bodySmall(
                        '${avgHitsPercentage.toStringAsFixed(0)}%',
                        fontWeight: FontWeight.bold,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          children: [
            AllRoundsTable(
              hitsPerDst: hitsPerDst,
              dst: dst,
              hits: hits,
              avgHitsPercentage: avgHitsPercentage,
              isStations: isStations,
              hitsPerSeq: hitsPerSeq,
              puttsPerSeq: puttsPerSeq,
              stationNames: stationNames,
            ),
          ],
        ),
      ),
    );
  }
}
