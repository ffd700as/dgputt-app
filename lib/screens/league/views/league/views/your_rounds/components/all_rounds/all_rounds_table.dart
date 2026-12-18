import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class AllRoundsTable extends StatelessWidget {
  final List<dynamic> hitsPerDst;
  final int hits;
  final double avgHitsPercentage;
  final List<String> dst;
  final bool isStations;
  final List<int> hitsPerSeq;
  final List<int> puttsPerSeq;
  final List<String>? stationNames;
  const AllRoundsTable({
    super.key,
    required this.hitsPerDst,
    required this.hits,
    required this.avgHitsPercentage,
    required this.dst,
    this.isStations = false,
    this.hitsPerSeq = const [],
    this.puttsPerSeq = const [],
    this.stationNames,
  });

  @override
  Widget build(BuildContext context) {
    if (isStations) {
      final int rows = hitsPerSeq.length;
      return DataTable(
        columnSpacing: context.appView.logicalWidth * 0.1,
        headingRowHeight: 22,
        headingTextStyle: context.appText.bodySmall.copyWith(
          fontWeight: FontWeight.bold,
          color: context.appColors.onSecondary,
        ),
        headingRowColor: WidgetStateProperty.resolveWith(
          (_) => context.appColors.secondary,
        ),
        dataTextStyle: context.appText.bodySmall,
        columns: const [
          DataColumn(label: Text('Station')),
          DataColumn(label: Text('Score')),
          DataColumn(label: Text('Hit %')),
        ],
        rows: List.generate(rows, (i) {
          final int putts = (i < puttsPerSeq.length) ? puttsPerSeq[i] : 0;
          final int hitsSeq = (i < hitsPerSeq.length) ? hitsPerSeq[i] : 0;
          final double pct = putts > 0 ? (hitsSeq / putts * 100.0) : 0.0;
          final String label =
              (stationNames != null && i < (stationNames!.length))
              ? stationNames![i]
              : 'Station ${i + 1}';
          return DataRow(
            color: WidgetStateProperty.resolveWith(
              (_) => context.appColors.surface,
            ),
            cells: [
              DataCell(Text(label)),
              DataCell(Text(hitsSeq.toString())),
              DataCell(Text('${pct.toStringAsFixed(1)}%')),
            ],
          );
        }),
      );
    }

    return DataTable(
      columnSpacing: context.appView.logicalWidth * 0.04,
      headingRowHeight: 20,
      headingTextStyle: context.appText.bodySmall.copyWith(
        fontWeight: FontWeight.bold,
        color: context.appColors.onSecondary,
      ),
      headingRowColor: WidgetStateProperty.resolveWith(
        (_) => context.appColors.secondary,
      ),
      dataTextStyle: context.appText.bodySmall,
      columns: [
        const DataColumn(label: Text('')),
        ...List<DataColumn>.generate(
          6,
          (index) => DataColumn(label: Text(dst[index])),
        ),
        const DataColumn(label: Text('Score')),
        const DataColumn(label: Text('')),
      ],
      rows: [
        DataRow(
          color: WidgetStateProperty.resolveWith(
            (_) => context.appColors.surface,
          ),
          cells: [
            DataCell(AppText.bodySmall('Score', fontWeight: FontWeight.bold)),
            ...List<DataCell>.generate(
              6,
              (index) => DataCell(Text(hitsPerDst[index + 1].toString())),
            ),
            DataCell(
              Text(
                hits.toString(),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            DataCell(
              Text(
                '${avgHitsPercentage.toStringAsFixed(0)}%',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
