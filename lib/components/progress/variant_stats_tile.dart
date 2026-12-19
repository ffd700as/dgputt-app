import 'package:dgputt/components/games/game_data_cards.dart';
import 'package:dgputt/constants/constants.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dgputt/components/progress/progress_over_time_temp.dart';
import 'package:dgputt/components/progress/variant_labels.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/providers/progress_provider.dart';
import 'package:dgputt/providers/progress_games_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

/// Returns the "perfect round" score for a given game and variant.
int getPerfectRound(String game, String variantKey) {
  if (game == 'shuffle') {
    return int.tryParse(variantKey.substring(variantKey.length - 2)) ?? 1;
  } else if (game == 'runsjo') {
    final codeString = variantKey.replaceFirst(game, '');
    final codeInt = int.tryParse(codeString.substring(0, 1)) ?? 0;
    return (codeInt <= 2) ? 10 : 22;
  } else if (game == 'stormputt') {
    return variantKey == 'stormputt18' ? 18 : 36;
  } else if (game == 'twenty') {
    return 20;
  } else if (game == 'fifty') {
    return 50;
  } else if (game == 'hundred' || game == 'froysa') {
    return 100;
  } else if (game == 'jyly') {
    return 1000;
  } else if (game == 'jylylong') {
    return 1000;
  } else if (game == 'survival') {
    return 18; // Placeholder
  } else if (game == 'streak') {
    return 0; // No fixed max - percentage computed from hits/putts
  } else {
    return 1;
  }
}

double _streakAvgPercent(Map<String, dynamic> stats) {
  final tp = (stats['totalPutts'] as num?)?.toDouble() ?? 0;
  final ts = (stats['totalScore'] as num?)?.toDouble() ?? 0;
  return tp > 0 ? (ts / tp) * 100 : 0.0;
}

double _streakPbPercent(num pb, {required bool pbFinishedEarly}) {
  if (pb <= 0) return 0.0;
  return pbFinishedEarly ? 100.0 : (pb / (pb + 1)) * 100;
}

/// Returns a sorted stats list based on the selected game.
List<Map<String, dynamic>> getSortedStatsList(
  List<Map<String, dynamic>> statsList,
  String selectedGame,
) {
  final List<Map<String, dynamic>> sortedStatsList =
      List<Map<String, dynamic>>.from(statsList);
  if (selectedGame == 'shuffle') {
    sortedStatsList.sort((Map<String, dynamic> a, Map<String, dynamic> b) {
      final String av = a['variant'] as String;
      final String bv = b['variant'] as String;
      final int puttsA = int.tryParse(av.substring(av.length - 2)) ?? 0;
      final int puttsB = int.tryParse(bv.substring(bv.length - 2)) ?? 0;
      if (puttsA != puttsB) return puttsA.compareTo(puttsB);
      final int codeA = int.tryParse(av.substring(0, av.length - 2)) ?? 0;
      final int codeB = int.tryParse(bv.substring(0, bv.length - 2)) ?? 0;
      return codeA.compareTo(codeB);
    });
  }
  if (selectedGame == 'twenty' ||
      selectedGame == 'fifty' ||
      selectedGame == 'hundred' ||
      selectedGame == 'streak') {
    sortedStatsList.sort((Map<String, dynamic> a, Map<String, dynamic> b) {
      final int ai =
          int.tryParse(
            (a['variant'] as String).replaceFirst(selectedGame, ''),
          ) ??
          0;
      final int bi =
          int.tryParse(
            (b['variant'] as String).replaceFirst(selectedGame, ''),
          ) ??
          0;
      return ai.compareTo(bi);
    });
  }
  return sortedStatsList;
}

/// Returns true if the variant's stats are considered inactive (e.g., too few rounds).
bool isVariantInactive(Map<String, dynamic> stats) {
  final int rounds = stats['rounds'] is int ? stats['rounds'] as int : 0;
  return rounds <= 20;
}

/// Builds a map of variant keys to their display labels for a given game and stats list.
Map<String, String> buildVariantLabelsMap(
  String selectedGame,
  List<Map<String, dynamic>> statsList,
  List<String?> dst,
) {
  final Map<String, String> labelsMap = {};
  for (final Map<String, dynamic> stats in statsList) {
    final String key = stats['variant'] as String;
    // final bool isSingleVariant = statsList.length == 1;
    final String label =
        (getVariantLabels(selectedGame, dst)[key.replaceFirst(
          selectedGame,
          '',
        )] ??
        key);
    labelsMap[key] = label;
  }
  return labelsMap;
}

/// A widget that displays statistics for game variants, including scores, PBs, and rounds.
class VariantStatsTile extends StatefulWidget {
  /// The list of stats, each as a map with keys such as 'variant', 'avgScore', 'pb', 'rounds'.
  final List<Map<String, dynamic>> statsList;

  /// The selected game key.
  final String selectedGame;

  /// The DST list for label generation.
  final List<String?> dst;

  /// The base color for the tile.
  final Color color;

  const VariantStatsTile({
    super.key,
    required this.statsList,
    required this.selectedGame,
    required this.dst,
    required this.color,
  });

  @override
  State<VariantStatsTile> createState() => _VariantStatsTileState();
}

class _VariantStatsTileState extends State<VariantStatsTile> {
  final Set<String> _expandedVariants = {};

  @override
  Widget build(BuildContext context) {
    // Read all providers at the top
    final totalUserData = Provider.of<ProgressProvider>(context).totalUserData;
    final selectedPeriod = Provider.of<ProgressGamesProvider>(context)
        .selectedPeriod;
    final dst = Provider.of<SettingsProvider>(context).dst;

    // Build labelsMap for all variants present in statsList using helper
    final Map<String, String> labelsMap = buildVariantLabelsMap(
      widget.selectedGame,
      widget.statsList,
      dst,
    );

    // Use the extracted sort helper
    final sortedStatsList = getSortedStatsList(
      widget.statsList,
      widget.selectedGame,
    );

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: sortedStatsList.length,
      itemBuilder: (context, idx) {
        final Map<String, dynamic> stats = Map<String, dynamic>.from(
          sortedStatsList[idx],
        );
        final String variantKey = stats['variant'] as String;
        final String label = labelsMap[variantKey] ?? '';

        // Use helpers for perfectRound and percent logic
        final int perfectRound = getPerfectRound(
          widget.selectedGame,
          variantKey,
        );
        final bool isInverse =
            widget.selectedGame == 'runsjo' || widget.selectedGame == 'hundred';
        final num? avgScore = stats['avgScore'] is num
            ? stats['avgScore'] as num
            : null;
        final num? pb = stats['pb'] is num ? stats['pb'] as num : null;

        final Color displayColor = widget.color;

        return Column(
          children: [
            Container(
              width: double.infinity,
              alignment: Alignment.center,
              margin: const EdgeInsets.symmetric(
                vertical: 4.0,
                horizontal: 0.0,
              ),
              decoration: BoxDecoration(
                //color: displayColor.withValues(alpha: 0.1),
                color: context.appColors.background,
                borderRadius: BorderRadius.circular(12.0),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 0, horizontal: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Builder(
                      builder: (context) {
                        final bool isSmall =
                            widget.selectedGame == 'runsjo' ||
                            widget.selectedGame == 'shuffle' ||
                            widget.selectedGame == 'stormputt';
                        if (widget.selectedGame == 'shuffle' &&
                            label.contains(',')) {
                          final parts = label.split(',');
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                parts[0],
                                style: TextStyle(
                                  color: context.appColors.textPrimary,
                                  fontWeight: FontWeight.bold,
                                  fontSize: isSmall ? 16 : 22,
                                  letterSpacing: 1.1,
                                ),
                              ),
                              Text(
                                parts.length > 1 ? parts[1].trim() : '',
                                style: TextStyle(
                                  color: context.appColors.textPrimary,
                                  fontWeight: FontWeight.bold,
                                  fontSize: isSmall ? 14 : 16,
                                  letterSpacing: 1.1,
                                ),
                              ),
                            ],
                          );
                        } else {
                          return Text(
                            label,
                            style: TextStyle(
                              color: context.appColors.textPrimary,
                              fontWeight: FontWeight.bold,
                              fontSize: isSmall ? 16 : 22,
                              letterSpacing: 1.1,
                            ),
                          );
                        }
                      },
                    ),
                    Row(
                      children: [
                        // gamedatacard with average
                        GameDataCard(
                          animationDuration: 300,
                          flex: 1,
                          color: context.appColors.secondary,
                          data: avgScore != null
                              ? (avgScore > 110
                                    ? avgScore.toStringAsFixed(0)
                                    : avgScore.toStringAsFixed(1))
                              : '-',
                          subtitle: 'avg',
                          percent: widget.selectedGame == 'streak'
                              ? _streakAvgPercent(stats)
                              : avgScore != null && perfectRound > 0
                              ? (isInverse
                                    ? (perfectRound / avgScore * 100)
                                    : (avgScore / perfectRound * 100))
                              : 0.0,
                        ),
                        // gamedatacard with pb
                        GameDataCard(
                          animationDuration: 300,
                          flex: 1,
                          color: kLightPurpleC,
                          data: pb != null ? pb.toStringAsFixed(0) : '-',
                          subtitle: 'pb',
                          percent: widget.selectedGame == 'streak'
                              ? (pb != null
                                    ? _streakPbPercent(
                                        pb,
                                        pbFinishedEarly:
                                            (stats['pbFinishedEarly']
                                                as bool?) ??
                                            false,
                                      )
                                    : 0.0)
                              : pb != null && perfectRound > 0
                              ? (isInverse
                                    ? (perfectRound / pb * 100)
                                    : (pb / perfectRound * 100))
                              : 0.0,
                        ),
                        // gamedatacard with rounds
                        GameDataCard(
                          animationDuration: 300,
                          flex: 1,
                          color: context.appColors.primary,
                          data: (stats['rounds'] as int).toString(),
                          subtitle: 'rounds',
                          percent: 0.0,
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8.0),
                      child: TextButton.icon(
                        icon: Icon(
                          _expandedVariants.contains(variantKey)
                              ? Icons.expand_less
                              : Icons.expand_more,
                          color: context.appColors.onSecondary,
                          size: 22,
                        ),
                        label: AppText.bodySmall(
                          _expandedVariants.contains(variantKey)
                              ? 'Hide Progress over time'
                              : 'Show Progress over time',
                          fontWeight: FontWeight.bold,
                          color: context.appColors.onSecondary,
                        ),
                        style: TextButton.styleFrom(
                          backgroundColor: context.appColors.secondary,
                          padding: const EdgeInsets.symmetric(
                            vertical: 0.0,
                            horizontal: 12.0,
                          ),
                          minimumSize: const Size(0, 0),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () {
                          setState(() {
                            final expanded = _expandedVariants.contains(
                              variantKey,
                            );
                            if (expanded) {
                              _expandedVariants.remove(variantKey);
                            } else {
                              _expandedVariants.add(variantKey);
                            }
                          });
                        },
                      ),
                    ),
                    if (_expandedVariants.contains(variantKey))
                      const Padding(
                        padding: EdgeInsets.only(bottom: 10.0),
                        child: null, // Placeholder for SizedBox
                      ),
                    if (_expandedVariants.contains(variantKey))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10.0),
                        child: SizedBox(
                          height: 350,
                          width: double.infinity,
                          child: ProgressOverTimeGraph(
                            totalUserData: totalUserData,
                            selectedGame: widget.selectedGame,
                            variantKey: variantKey,
                            selectedPeriod: selectedPeriod,
                            color: displayColor,
                            variantLabels: labelsMap,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
