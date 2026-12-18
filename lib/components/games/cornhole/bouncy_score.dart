import 'package:material_ui/material_ui.dart';

class BouncyScore extends StatefulWidget {
  final int score;
  final TextStyle style;

  const BouncyScore({super.key, required this.score, required this.style});

  @override
  State<BouncyScore> createState() => _BouncyScoreState();
}

class _BouncyScoreState extends State<BouncyScore>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  );
  late final _scale = Tween(
    begin: 1.0,
    end: 1.15,
  ).animate(CurvedAnimation(parent: _c, curve: Curves.easeOutBack));

  int _old = 0;

  @override
  void didUpdateWidget(covariant BouncyScore oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.score != oldWidget.score) {
      _old = oldWidget.score;
      _c.forward(from: 0).then((_) => _c.reverse());
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scale,
      child: TweenAnimationBuilder<double>(
        duration: const Duration(milliseconds: 250),
        tween: Tween(begin: _old.toDouble(), end: widget.score.toDouble()),
        builder: (_, value, __) =>
            Text(value.toStringAsFixed(0), style: widget.style),
      ),
    );
  }
}
