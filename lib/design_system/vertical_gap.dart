import 'package:flutter/widgets.dart';

/// Reusable spacing widget for vertical gaps in the layout.
class VerticalGap extends StatelessWidget {
  const VerticalGap._(this.height, {super.key});

  final double height;

  const VerticalGap.tiny({Key? key}) : this._(4, key: key);
  const VerticalGap.small({Key? key}) : this._(8, key: key);
  const VerticalGap.medium({Key? key}) : this._(16, key: key);
  const VerticalGap.large({Key? key}) : this._(24, key: key);
  const VerticalGap.xLarge({Key? key}) : this._(32, key: key);
  const VerticalGap.custom(double height, {Key? key})
    : this._(height, key: key);

  @override
  Widget build(BuildContext context) => SizedBox(height: height);
}
