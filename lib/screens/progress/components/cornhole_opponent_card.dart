import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

/// Card specialized for Cornhole variants (opponent + distance).
/// Builds 3 sections (Chris/Sam/Taylor) with expandable distance tables.
class CornholeOpponentCard extends StatelessWidget {
  final List<String?> dst;
  final Color color; // kept for API compatibility; not used in the white design
  final Map<String, dynamic> totalUserData;
  final String selectedPeriod;

  const CornholeOpponentCard({
    super.key,
    required this.dst,
    required this.color,
    required this.totalUserData,
    required this.selectedPeriod,
  });

  static const List<String> _opponents = [
    'Chris', // 0
    'Sam', // 1
    'Taylor', // 2
    'Opponent 4', // 3
    'Opponent 5', // 4
    'Opponent 6', // 5
    'Opponent 7', // 6
    'Opponent 8', // 7
    'Opponent 9', // 8
    'Cornhole League', // 9 -> league bucket saved as cornhole9{dst}
  ];

  @override
  Widget build(BuildContext context) {
    final stats = _computeCornholeStats(totalUserData, selectedPeriod);

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (int opp = 0; opp < _opponents.length; opp++) ...[
            if (([
                  for (int i = 0; i < dst.length; i++)
                    stats['$opp$i']?.games ?? 0,
                ].fold<int>(0, (a, b) => a + b)) >
                0) ...[
              _OpponentExpansion(
                opponentName: _opponents[opp],
                rows: [
                  for (int i = 0; i < dst.length; i++)
                    _CornholeRow(
                      distance: dst[i] ?? '',
                      games: stats['$opp$i']?.games ?? 0,
                      yourWins: stats['$opp$i']?.yourWins ?? 0,
                      oppWins: stats['$opp$i']?.oppWins ?? 0,
                      yourScore: stats['$opp$i']?.yourScore ?? 0,
                      oppScore: stats['$opp$i']?.oppScore ?? 0,
                    ),
                ],
              ),
              const VerticalGap.small(),
            ],
          ],
        ],
      ),
    );
  }

  static int _toInt(dynamic val) {
    if (val is int) return val;
    if (val is num) return val.round();
    if (val is String) return int.tryParse(val) ?? 0;
    return 0;
  }

  static Map<String, _CornholeAgg> _computeCornholeStats(
    Map<String, dynamic> totalUserData,
    String selectedPeriod,
  ) {
    final Map<String, _CornholeAgg> out = {};

    // Stats-per-game map lives under totalUserData['statsPerGame']
    final spgDyn = totalUserData['statsPerGame'];
    final Map<String, dynamic> spg = spgDyn is Map<String, dynamic>
        ? spgDyn
        : spgDyn is Map
        ? Map<String, dynamic>.from(spgDyn)
        : const {};

    for (final entry in spg.entries) {
      final key = entry.key;
      final value = entry.value;
      // Accept both current 'cornhole' and legacy 'charlotte' prefixes
      if (!(key.startsWith('cornhole') || key.startsWith('charlotte'))) {
        continue;
      }
      if (value is! Map) continue;

      // Parse variant suffix: opponent (first digit) + distance index (1-2 digits)
      String? variantCode(String rawKey) {
        const String a = 'cornhole';
        const String b = 'charlotte';
        String suffix = '';
        if (rawKey.startsWith(a)) {
          suffix = rawKey.substring(a.length);
        } else if (rawKey.startsWith(b)) {
          suffix = rawKey.substring(b.length);
        } else {
          return null;
        }
        if (suffix.length < 2 || suffix.length > 3) return null;
        for (final int code in suffix.codeUnits) {
          if (code < 48 || code > 57) return null;
        }
        return suffix;
      }

      final code = variantCode(key); // e.g., 01, 210
      if (code == null) continue;
      if (code.length < 2) continue;

      final opp = int.tryParse(code.substring(0, 1));
      final dist = int.tryParse(code.substring(1));
      if (opp == null || dist == null || opp < 0 || opp > 9) {
        continue; // 0..8 opponents, 9 = league
      }

      final rounds = _toInt(value['rounds']);
      final wins = _toInt(value['wins']);
      final myScore = _toInt(value['score']);
      final oppScore = _toInt(value['opponentScore']);

      final mapKey = '$opp$dist';
      final agg = out.putIfAbsent(mapKey, () => _CornholeAgg());

      // Aggregate per variant (sum Cornhole + Charlotte buckets)
      agg.games += rounds;
      agg.yourWins += wins;
      agg.oppWins += (rounds - wins);
      agg.yourScore += myScore;
      agg.oppScore += oppScore;
    }

    return out;
  }
}

class _CornholeTable extends StatelessWidget {
  final List<_CornholeRow> rows;
  const _CornholeTable({required this.rows});

  @override
  Widget build(BuildContext context) {
    // Only show rows that have at least one game
    final visible = rows.where((r) => r.games > 0).toList();
    if (visible.isEmpty) {
      return const SizedBox.shrink();
    }

    // Horizontal scroll so all columns remain visible on small screens
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.only(bottom: 4),
      child: DataTable(
        columnSpacing: 16,
        columns: [
          DataColumn(
            label: AppText.bodySmall(
              'Distance',
              fontWeight: FontWeight.bold,
              color: context.appColors.onSecondary,
            ),
          ),
          DataColumn(
            label: AppText.bodySmall(
              'Games',
              fontWeight: FontWeight.bold,
              color: context.appColors.onSecondary,
            ),
          ),
          DataColumn(
            label: AppText.bodySmall(
              'You',
              fontWeight: FontWeight.bold,
              color: context.appColors.onSecondary,
            ),
          ),
          DataColumn(
            label: AppText.bodySmall(
              'Opp',
              fontWeight: FontWeight.bold,
              color: context.appColors.onSecondary,
            ),
          ),
          DataColumn(
            label: AppText.bodySmall(
              'Scores',
              fontWeight: FontWeight.bold,
              color: context.appColors.onSecondary,
            ),
          ),
        ],
        rows: List<DataRow>.generate(visible.length, (index) {
          final r = visible[index];

          Widget numCell(String s) => Align(
            alignment: Alignment.centerRight,
            child: AppText.bodySmall(s),
          );

          return DataRow(
            cells: [
              DataCell(AppText.bodySmall(r.distance)),
              DataCell(numCell(r.games.toString())),
              DataCell(numCell(r.yourWins.toString())),
              DataCell(numCell(r.oppWins.toString())),
              DataCell(numCell('${r.yourScore}-${r.oppScore}')),
            ],
          );
        }),
      ),
    );
  }
}

class _CornholeRow {
  final String distance;
  final int games;
  final int yourWins;
  final int oppWins;
  final int yourScore;
  final int oppScore;
  const _CornholeRow({
    required this.distance,
    required this.games,
    required this.yourWins,
    required this.oppWins,
    required this.yourScore,
    required this.oppScore,
  });
}

class _CornholeAgg {
  int games = 0;
  int yourWins = 0;
  int oppWins = 0;
  int yourScore = 0;
  int oppScore = 0;
}

class _OpponentExpansion extends StatelessWidget {
  final String opponentName;
  final List<_CornholeRow> rows;

  const _OpponentExpansion({required this.opponentName, required this.rows});

  @override
  Widget build(BuildContext context) {
    // Aggregate totals for header
    int totalGames = 0;
    int totalYourWins = 0;
    int totalOppWins = 0;
    int totalYourScore = 0;
    int totalOppScore = 0;
    for (final r in rows) {
      totalGames += r.games;
      totalYourWins += r.yourWins;
      totalOppWins += r.oppWins;
      totalYourScore += r.yourScore;
      totalOppScore += r.oppScore;
    }

    return Card(
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 8.0),
        backgroundColor: context.appColors.surface,
        collapsedBackgroundColor: context.appColors.surface,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppText.body('You vs $opponentName', fontWeight: FontWeight.bold),
            const VerticalGap.tiny(),
            AppText.bodySmall(
              'Games $totalGames • Wins $totalYourWins • Losses $totalOppWins • Scores $totalYourScore-$totalOppScore',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 8, right: 8, bottom: 8),
            child: _CornholeTable(rows: rows),
          ),
        ],
      ),
    );
  }
}
