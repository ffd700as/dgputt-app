import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/app_text.dart';

/// Table showing rated Jyly rounds: Round #, Date & Time, Score, Δ Rating.
class JylyRatedRoundsTable extends StatelessWidget {
  final List<dynamic> rounds;
  final int? liveRating;

  const JylyRatedRoundsTable({
    super.key,
    required this.rounds,
    this.liveRating,
  });

  @override
  Widget build(BuildContext context) {
    if (rounds.isEmpty) {
      return AppText.body('No rounds available', context: context);
    }

    DateTime? parseDate(dynamic value) {
      if (value is DateTime) {
        return value;
      }
      if (value == null) {
        return null;
      }
      try {
        return DateTime.parse(value.toString());
      } catch (_) {
        return null;
      }
    }

    final sortedRounds = rounds.toList()
      ..sort((a, b) {
        final dtA = parseDate(a['dateTime']);
        final dtB = parseDate(b['dateTime']);
        if (dtA == null && dtB == null) return 0;
        if (dtA == null) return 1;
        if (dtB == null) return -1;
        return dtB.compareTo(dtA);
      });

    final scoreList = sortedRounds
        .map((r) => (r['score'] is num) ? (r['score'] as num).toDouble() : null)
        .where((s) => s != null)
        .cast<double>()
        .toList();
    final avg = scoreList.isNotEmpty
        ? scoreList.reduce((a, b) => a + b) / scoreList.length
        : 0.0;

    return DataTable(
      columns: const [
        DataColumn(label: Text('Date')),
        DataColumn(label: Text('Score')),
        DataColumn(label: Text('Δ')),
      ],
      rows: List.generate(sortedRounds.length, (idx) {
        final round = sortedRounds[idx];
        final dt = parseDate(round['dateTime']);
        final score = (round['score'] is num)
            ? (round['score'] as num).toInt()
            : null;
        final diff = (score != null) ? (score - avg) : null;
        final isBelowThreshold = score != null && score < avg - 100;

        return DataRow(
          color: WidgetStateProperty.resolveWith<Color?>(
            (states) => isBelowThreshold ? context.appColors.errorMuted : null,
          ),
          cells: [
            DataCell(
              Text(dt != null ? DateFormat('dd.MM.yy HH:mm').format(dt) : '-'),
            ),
            DataCell(
              Text(
                score?.toString() ?? '-',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            DataCell(
              diff != null
                  ? Text(
                      diff >= 0 ? '+${diff.toInt()}' : '${diff.toInt()}',
                      style: TextStyle(
                        color: diff >= 0
                            ? context.appColors.success
                            : context.appColors.error,
                      ),
                    )
                  : AppText.body('-', context: context),
            ),
          ],
        );
      }),
    );
  }
}
