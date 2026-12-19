import 'package:dgputt/constants/constants.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class ProgressBar extends StatelessWidget {
  final double? percent;
  final int? score;
  final double? pbMarkerlineWidth;
  final double? avgMarkerlineWidth;
  final double? ghostMarkerlineWidth;
  final int? putts;
  final bool? halfWay;

  const ProgressBar({
    super.key,
    this.percent,
    this.score,
    this.pbMarkerlineWidth,
    this.avgMarkerlineWidth,
    this.putts,
    this.ghostMarkerlineWidth,
    this.halfWay,
  });

  @override
  Widget build(BuildContext context) {
    final double width = context.appView.logicalWidth;
    return Container(
      decoration: BoxDecoration(color: context.appColors.surface),
      alignment: Alignment.centerLeft,
      height: 25,
      width: width,
      child: Stack(
        children: [
          // score progress
          AnimatedContainer(
            alignment: Alignment.centerRight,
            color: context.appColors.successMutedStrong,
            width: width * (score! / putts!),
            height: double.infinity,
            duration: const Duration(seconds: 1),
          ),
          // pb marker line
          MarkerLine(
            width: pbMarkerlineWidth,
            color: kLightPurpleC,
            duration: const Duration(milliseconds: 800),
          ),
          // avg marker line
          MarkerLine(
            width: avgMarkerlineWidth,
            color: context.appColors.secondary,
            duration: const Duration(milliseconds: 1000),
          ),
          // ghost marker line
          MarkerLine(
            width: ghostMarkerlineWidth,
            color: context.appColors.ctaPrimary,
            duration: const Duration(seconds: 1),
          ),
          // halfway marker line
          halfWay!
              ? MarkerLine(
                  width: width * 0.5,
                  color: context.appColors.textPrimary,
                  duration: const Duration(seconds: 1),
                )
              : Container(),
        ],
      ),
    );
  }
}

class MarkerLine extends StatelessWidget {
  final double? width;
  final Color? color;
  final Duration? duration;

  const MarkerLine({super.key, this.width, this.color, this.duration});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: duration!,
      curve: Curves.easeInOut,
      width: width,
      decoration: BoxDecoration(
        border: Border(right: BorderSide(width: 4, color: color!)),
      ),
    );
  }
}
