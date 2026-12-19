import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class DistanceStrip extends StatelessWidget {
  final List<String?> distances;
  final List<int> hitsPerDst;
  final List<int> missesPerDst;
  final int roundDst;
  final bool isFinished;
  final bool isRienk;
  final ScrollController controller;
  final int pbIndex;
  final int avgIndex;

  const DistanceStrip({
    super.key,
    required this.distances,
    required this.hitsPerDst,
    required this.missesPerDst,
    required this.roundDst,
    required this.isFinished,
    required this.controller,
    required this.pbIndex,
    required this.avgIndex,
    required this.isRienk,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 60,
      child: ListView.builder(
        controller: controller,
        scrollDirection: Axis.horizontal,
        itemCount: distances.length,
        padding: const EdgeInsets.symmetric(horizontal: 5),
        itemBuilder: (ctx, index) {
          final absIndex = index;
          final bool isPb = (pbIndex == absIndex);
          final bool isAvg = (avgIndex == absIndex);

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4.0),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 500),
              width: 50,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: hitsPerDst[absIndex] > 0
                    ? context.appColors.successMutedStrong
                    : (roundDst == absIndex && !isFinished
                          ? context.appColors.primary
                          : (roundDst == absIndex && isFinished
                                ? context.appColors.error
                                : context.appColors.errorMuted)),
                border: Border.all(
                  width: 0.5,
                  color: context.appColors.surface,
                ),
              ),
              child: Stack(
                children: [
                  Align(
                    alignment: Alignment.topLeft,
                    child: Padding(
                      padding: const EdgeInsets.all(4.0),
                      child: Text(
                        distances[absIndex]!,
                        style: Theme.of(ctx).appText.bodySmall.copyWith(
                          fontWeight: FontWeight.bold,
                          color: roundDst == absIndex
                              ? context.appColors.onPrimary
                              : context.appColors.onSurface,
                        ),
                      ),
                    ),
                  ),
                  Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(
                        (missesPerDst[absIndex] / 3).ceil(),
                        (row) => Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(
                            (row < (missesPerDst[absIndex] / 3).floor())
                                ? 3
                                : missesPerDst[absIndex] % 3,
                            (_) => Icon(
                              isRienk ? Icons.circle : Icons.favorite,
                              size: 10,
                              color: context.appColors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (isPb && isAvg)
                    Positioned(
                      bottom: 4,
                      left: 0,
                      right: 0,
                      child: Center(child: AppText.bodySmall('AVG-PB')),
                    ),
                  if (isPb && !isAvg)
                    Positioned(
                      bottom: 4,
                      left: 0,
                      right: 0,
                      child: Center(child: AppText.bodySmall('PB')),
                    ),
                  if (isAvg && !isPb)
                    Positioned(
                      bottom: 4,
                      left: 0,
                      right: 0,
                      child: Center(child: AppText.bodySmall('AVG')),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
