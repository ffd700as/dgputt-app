import 'dart:async';

import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:dgputt/services/sound_effects_service.dart';

/// "3, 2, 1, Go!" before a clock starts, with a beep and a haptic on every
/// step. It fills the space it is given (the score buttons area), so the
/// rest of the screen stays visible. [onGo] fires as "Go!" shows;
/// [onCancel] when the player taps Cancel. Sounds play with the silent
/// switch on (see [SoundEffectsService]), and the haptics come through
/// either way.
class StartCountdown extends StatefulWidget {
  const StartCountdown({
    super.key,
    required this.onGo,
    required this.onCancel,
    this.from = 3,
  });

  /// Sounds the countdown plays; load them early with
  /// [SoundEffectsService.preload], e.g. when the Start button shows.
  static const List<SoundEffect> sounds = [SoundEffect.countdown];

  final VoidCallback onGo;
  final VoidCallback onCancel;
  final int from;

  @override
  State<StartCountdown> createState() => _StartCountdownState();
}

class _StartCountdownState extends State<StartCountdown> {
  static const Duration _step = Duration(milliseconds: 800);

  final SoundEffectsService _sounds = SoundEffectsService.instance;
  late int _count = widget.from;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // One sound for the whole count, started with it: its beeps fall on
    // the beats. The count never waits for it (if it isn't loaded yet it
    // starts late, or not at all; the service logs why).
    unawaited(_sounds.play(SoundEffect.countdown));
    _beat();
    _timer = Timer.periodic(_step, (_) => _advance());
  }

  void _advance() {
    if (!mounted) return;
    setState(() => _count--);
    _beat();
    if (_count <= 0) {
      _timer?.cancel();
      widget.onGo();
    }
  }

  void _beat() {
    final bool go = _count <= 0;
    unawaited(
      go ? HapticFeedback.heavyImpact() : HapticFeedback.selectionClick(),
    );
  }

  void _cancel() {
    _timer?.cancel();
    unawaited(_sounds.stop(SoundEffect.countdown));
    widget.onCancel();
  }

  @override
  void dispose() {
    // "Go!" plays out after this; a count dropped before it goes quiet.
    _timer?.cancel();
    if (_count > 0) unawaited(_sounds.stop(SoundEffect.countdown));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool go = _count <= 0;
    return Column(
      children: [
        Expanded(
          // The current count is always what's painted; the pop only
          // scales it, so a stalled animation can't leave an old number
          // on screen.
          child: TweenAnimationBuilder<double>(
            key: ValueKey<int>(_count),
            tween: Tween<double>(begin: 1.15, end: 1),
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutBack,
            builder: (context, scale, child) =>
                Transform.scale(scale: scale, child: child),
            child: FittedBox(
              fit: BoxFit.contain,
              child: AppText.heading1(
                go ? 'Go!' : '$_count',
                color: go
                    ? context.appColors.success
                    : context.appColors.onSurface,
              ),
            ),
          ),
        ),
        AppButton.ghost(label: 'Cancel', onPressed: go ? null : _cancel),
      ],
    );
  }
}
