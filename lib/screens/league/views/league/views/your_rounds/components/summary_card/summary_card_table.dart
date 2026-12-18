import 'package:dgputt/providers/league/active_league/your_rounds_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class SummaryCardTable extends StatelessWidget {
  final List<String> dst;
  const SummaryCardTable({super.key, required this.dst});

  @override
  Widget build(BuildContext context) {
    final provider = context.read<YourRoundsProvider>();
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
        const DataColumn(label: Text('')),
      ],
      rows: [
        DataRow(
          color: WidgetStateProperty.resolveWith(
            (_) => context.appColors.surface,
          ),
          cells: [
            DataCell(AppText.bodySmall('Hits', fontWeight: FontWeight.bold)),
            ...List<DataCell>.generate(
              6,
              (index) => DataCell(
                Text(provider.totalHitsPerDst[index + 1].toString()),
              ),
            ),
            DataCell(
              Text(
                provider.totalHits.toString(),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        DataRow(
          color: WidgetStateProperty.resolveWith(
            (_) => context.appColors.surface,
          ),
          cells: [
            DataCell(AppText.label('Putts')),
            ...List<DataCell>.generate(
              6,
              (index) => DataCell(
                AppText.label(provider.totalPuttsPerDst[index + 1].toString()),
              ),
            ),
            DataCell(
              Text(
                provider.totalPutts.toString(),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        DataRow(
          color: WidgetStateProperty.resolveWith(
            (_) => context.appColors.surface,
          ),
          cells: [
            DataCell(AppText.label('% hits')),
            ...List<DataCell>.generate(
              6,
              (index) => DataCell(
                Text(
                  provider.totalPuttsPerDst[index + 1] == 0
                      ? '-'
                      : '${((provider.totalHitsPerDst[index + 1] / provider.totalPuttsPerDst[index + 1]) * 100).toStringAsFixed(0)}%',
                  style: context.appText.label.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            DataCell(
              Text(
                '${provider.avgPercent.toStringAsFixed(0)}%',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
