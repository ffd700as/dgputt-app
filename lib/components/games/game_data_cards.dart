import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:material_ui/material_ui.dart';

class GameDataCards extends StatelessWidget {
  final double? avg;
  final double? percent;
  final int? score;
  final int? putts;
  final int? pb;
  final bool? hits;
  final bool? jyly;
  final double? avgPercent;
  final double? pbPercent;

  const GameDataCards({
    super.key,
    this.avg,
    this.percent,
    this.score,
    this.pb,
    this.hits,
    this.putts,
    this.jyly,
    this.avgPercent,
    this.pbPercent,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Row(
      children: [
        GameDataCard(
          flex: 1,
          color: colors.info,
          data: jyly! ? avg!.toStringAsFixed(0) : avg!.toStringAsFixed(1),
          subtitle: 'avg',
          percent: avgPercent,
          animationDuration: 500,
        ),
        GameDataCard(
          flex: 1,
          color: colors.success,
          data: score.toString(),
          subtitle: hits! ? 'hits' : 'score',
          percent: percent,
          animationDuration: 800,
        ),
        GameDataCard(
          color: colors.warning,
          flex: 1,
          data: pb.toString(),
          subtitle: 'pb',
          percent: pbPercent,
          animationDuration: 600,
        ),
      ],
    );
  }
}

class GameDataCard extends StatelessWidget {
  final int? flex;
  final String? data;

  /// Shown as it is, instead of counting up to [data]: a time, a decimal, or
  /// '-' for nothing yet.
  final String? text;
  final String? subtitle;
  final double? percent;

  /// Decimals shown in [percent].
  final int percentDecimals;
  final Color? color;
  final int animationDuration;

  const GameDataCard({
    super.key,
    this.flex,
    this.data,
    this.text,
    this.subtitle,
    this.color,
    this.percent,
    this.percentDecimals = 1,
    required this.animationDuration,
  });

  @override
  Widget build(BuildContext context) {
    return Flexible(
      flex: flex!,
      child: Card(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 2),
          decoration: BoxDecoration(
            color: color!.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          width: double.infinity,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (text case final text?)
                FittedBox(fit: BoxFit.scaleDown, child: AppText.heading2(text))
              else
                TweenAnimationBuilder(
                  tween: Tween<double>(begin: 0, end: double.parse(data!)),
                  duration: Duration(milliseconds: animationDuration),
                  builder: (BuildContext context, double value, Widget? child) {
                    return AppText.heading2(value.toInt().toString());
                  },
                ),
              AppText.bodySmall(subtitle!.toUpperCase()),
              AppText.bodySmall(
                percent == 100.0
                    ? '100%'
                    : percent == 0.0
                    ? '-'
                    : '${percent!.toStringAsFixed(percentDecimals)}%',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
