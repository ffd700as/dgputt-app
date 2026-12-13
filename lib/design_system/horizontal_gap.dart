import 'package:flutter/widgets.dart';

/// Shared horizontal spacing component mirroring [VerticalGap].
class HorizontalGap extends StatelessWidget {
  const HorizontalGap._(this.width, {super.key});

  final double width;

  const HorizontalGap.tiny({Key? key}) : this._(4, key: key);
  const HorizontalGap.small({Key? key}) : this._(8, key: key);
  const HorizontalGap.medium({Key? key}) : this._(16, key: key);
  const HorizontalGap.large({Key? key}) : this._(24, key: key);
  const HorizontalGap.xLarge({Key? key}) : this._(32, key: key);
  const HorizontalGap.custom(double width, {Key? key})
    : this._(width, key: key);

  @override
  Widget build(BuildContext context) => SizedBox(width: width);
}
