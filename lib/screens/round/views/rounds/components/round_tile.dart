import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/models/round/round.dart';
import 'package:dgputt/models/round/course.dart';
import 'package:dgputt/providers/round/course_provider.dart';
import 'package:dgputt/providers/round/round_type_provider.dart';
import 'package:dgputt/providers/round/course_layout_provider.dart';
import 'package:dgputt/models/round/course_layout.dart';
import 'package:dgputt/models/settings/round_type_def.dart';
import 'package:dgputt/utils/putt_points.dart';

import 'share_round_sheet.dart';

import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';

class RoundTile extends StatelessWidget {
  final Round round;
  final VoidCallback onTap;
  const RoundTile({super.key, required this.round, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final courseProvider = Provider.of<CourseProvider>(context);
    final typeProvider = Provider.of<RoundTypeProvider>(context);

    Course? course;
    final match = courseProvider.courses
        .where((c) => c.id == round.courseId)
        .toList();
    if (match.isNotEmpty) course = match.first;

    bool finished = round.isFinished;

    RoundTypeDef? def;
    if (round.type == RoundType.custom && round.customTypeId != null) {
      try {
        def = typeProvider.types.firstWhere((t) => t.id == round.customTypeId);
      } catch (_) {}
    } else if (round.type != null) {
      try {
        def = typeProvider.types.firstWhere((t) => t.id == round.type!.name);
      } catch (_) {}
    }

    final colors = def != null
        ? [def.color1, def.color2]
        : [context.appColors.secondary, context.appColors.ctaPrimary];
    final icon = def?.icon ?? Icons.sports_golf;
    final typeTitle = def?.title ?? (round.type?.name ?? '');

    final courseName = course?.name ?? round.courseId;
    final layoutProvider = Provider.of<CourseLayoutProvider>(context);
    CourseLayout? layout = layoutProvider.getLayout(round.layoutId);
    final layoutName = layout?.name ?? round.layoutId;
    final coursePar = round.totalParSnapshot;

    // Stats
    final putts = round.putts?.values.expand((l) => l) ?? <RoundPutt>[];
    final c1xPutts = putts.where((p) => p.dstIndex >= 2 && p.dstIndex <= 4);
    final c1x = c1xPutts.length;
    final c1xHits = c1xPutts.where((p) => p.hit).length;
    final c2Putts = putts.where((p) => p.dstIndex == 5 || p.dstIndex == 6);
    final c2 = c2Putts.length;
    final c2Hits = c2Putts.where((p) => p.hit).length;
    int puttingScore = 0;
    for (final p in putts) {
      puttingScore += p.hit ? hitPoints(p.dstIndex) : missPenalty(p.dstIndex);
    }

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            gradient: LinearGradient(
              colors: colors,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () {
                      // You can add an action here if needed
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            icon,
                            color: context.appColors.surface,
                            size: 16,
                          ),
                          const HorizontalGap.tiny(),
                          AppText.bodySmall(
                            typeTitle,
                            fontWeight: FontWeight.bold,
                            color: context.appColors.onSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (finished)
                    InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () {
                        ShareRoundSheet.open(
                          context,
                          round,
                          layout: layout,
                          typeDef: def,
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(4.0),
                        child: Icon(
                          Icons.share,
                          color: context.appColors.surface,
                          size: 18,
                        ),
                      ),
                    ),
                  if (!finished)
                    Padding(
                      padding: const EdgeInsets.all(4.0),
                      child: Icon(
                        Icons.adaptive.arrow_forward,
                        color: context.appColors.surface,
                        size: 18,
                      ),
                    ),
                ],
              ),
              const VerticalGap.tiny(),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppText.body(
                          courseName,
                          overflow: TextOverflow.ellipsis,
                          fontWeight: FontWeight.bold,
                          color: context.appColors.onSecondary,
                        ),
                        AppText.bodySmall(
                          layoutName,
                          overflow: TextOverflow.ellipsis,
                          color: context.appColors.onSecondary,
                        ),
                      ],
                    ),
                  ),
                  AppText.bodySmall(
                    'Par $coursePar',
                    color: context.appColors.onSecondary,
                  ),
                ],
              ),
              const VerticalGap.small(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Container(
                    width: 80,
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(50),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        AppText.body(
                          c1x == 0
                              ? '0%'
                              : '${((c1xHits / c1x) * 100).round()}%',
                          fontWeight: FontWeight.bold,
                          color: context.appColors.onSecondary,
                        ),
                        AppText.label(
                          'C1x',
                          color: context.appColors.onSecondary,
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 80,
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(50),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        AppText.body(
                          c2 == 0 ? '0%' : '${((c2Hits / c2) * 100).round()}%',
                          fontWeight: FontWeight.bold,
                          color: context.appColors.onSecondary,
                        ),
                        AppText.label(
                          'C2',
                          color: context.appColors.onSecondary,
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 80,
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(50),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        AppText.body(
                          '$puttingScore',
                          fontWeight: FontWeight.bold,
                          color: context.appColors.onSecondary,
                        ),
                        AppText.label(
                          'Putt Score',
                          color: context.appColors.onSecondary,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
