import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:material_ui/material_ui.dart';

class Scoresheet extends StatelessWidget {
  final double? size;
  final List<int>? score;
  final int? gameInit;
  final int? itemCount;
  final int? crossAxisCount;
  final double? childAspectRatio;
  final bool? stormputt;
  final List? dst;

  const Scoresheet({
    super.key,
    this.size,
    this.score,
    this.gameInit,
    this.itemCount,
    this.crossAxisCount,
    this.childAspectRatio,
    this.stormputt,
    this.dst,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final spacing = context.appSpacing;
    return Container(
      margin: EdgeInsets.symmetric(horizontal: spacing.verticalXs),
      alignment: Alignment.center,
      width: double.infinity,
      color: colors.background,
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        shrinkWrap: true,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: crossAxisCount!,
          childAspectRatio: childAspectRatio!,
          crossAxisSpacing: spacing.verticalXs,
        ),
        itemCount: itemCount,
        itemBuilder: (context, index) {
          return !stormputt!
              ? ScoresheetCell(
                  height: size,
                  width: size,
                  color: gameInit == index
                      ? colors.primary
                      : gameInit! > index
                      ? colors.success.withValues(alpha: 0.15)
                      : colors.error.withValues(alpha: 0.15),
                  score: gameInit! <= index ? '-' : score![index].toString(),
                  textColor: gameInit! > index
                      ? colors.success
                      : gameInit! == index
                      ? colors.onPrimary
                      : colors.error,
                )
              : Column(
                  children: [
                    Center(
                      child: AppText.bodySmall(
                        dst![index],
                        context: context,
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                    ),
                    ScoresheetCell(
                      height: size,
                      width: size,
                      color: gameInit == index
                          ? colors.primary
                          : gameInit! > index
                          ? colors.success.withValues(alpha: 0.15)
                          : colors.error.withValues(alpha: 0.15),
                      score: gameInit! <= index
                          ? '-'
                          : score![index + 1].toString(),
                      textColor: gameInit! > index
                          ? colors.success
                          : gameInit! == index
                          ? colors.onPrimary
                          : colors.error,
                    ),
                  ],
                );
        },
      ),
    );
  }
}

class ScoresheetCell extends StatelessWidget {
  final String? score;
  final Color? color;
  final Color? textColor;
  final double? height;
  final double? width;

  const ScoresheetCell({
    super.key,
    this.score,
    this.color,
    this.height,
    this.width,
    this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final text = context.appText;
    final spacing = context.appSpacing;
    final radius = BorderRadius.circular(context.appDimensions.radiusCard);
    return AnimatedContainer(
      duration: spacing.animationDuration,
      height: height,
      width: width,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        borderRadius: radius,
        border: Border.all(width: 0.5, color: colors.surface),
      ),
      child: FittedBox(
        child: Text(
          score!,
          style: text.heading2.copyWith(
            color: textColor ?? colors.onBackground,
          ),
        ),
      ),
    );
  }
}
