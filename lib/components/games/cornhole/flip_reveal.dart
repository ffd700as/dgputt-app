import 'dart:math';

import 'package:material_ui/material_ui.dart';

class FlipReveal extends StatelessWidget {
  final bool revealed;
  final Widget front; // shows "?"
  final Widget back;

  const FlipReveal({
    super.key,
    required this.revealed,
    required this.front,
    required this.back,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      duration: const Duration(milliseconds: 1000),
      tween: Tween(begin: 0, end: revealed ? 1 : 0),
      builder: (_, t, __) {
        final isBack = t > 0.5;
        final angle = pi * t;
        return Transform(
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.001)
            ..rotateY(angle),
          alignment: Alignment.center,
          child: isBack
              ? Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()..rotateY(pi),
                  child: back,
                )
              : front,
        );
      },
    );
  }
}
