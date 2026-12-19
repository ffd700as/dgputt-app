import 'dart:async';

import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/models/round_timer.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:material_ui/material_ui.dart';

/// Play time of a round: counts up while running, frozen when paused or done.
/// Renders nothing for a round that has not been started.
class RoundTimeLabel extends StatefulWidget {
  final LeagueEventProvider value;
  final int index;

  const RoundTimeLabel({super.key, required this.value, required this.index});

  static String format(Duration d) {
    final int h = d.inHours;
    final String mm = (d.inMinutes % 60).toString().padLeft(2, '0');
    final String ss = (d.inSeconds % 60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$mm:$ss' : '${d.inMinutes}:$ss';
  }

  @override
  State<RoundTimeLabel> createState() => _RoundTimeLabelState();
}

class _RoundTimeLabelState extends State<RoundTimeLabel> {
  Timer? _ticker;

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _syncTicker(bool running) {
    if (running && _ticker == null) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else if (!running && _ticker != null) {
      _ticker!.cancel();
      _ticker = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final RoundTimer? timer = widget.value.roundTimers[widget.index];
    _syncTicker(timer?.isRunning ?? false);
    if (timer == null) return const SizedBox.shrink();

    final Color color = timer.isRunning
        ? context.appColors.primary
        : context.appColors.textMuted;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.timer_outlined, size: 16, color: color),
        const SizedBox(width: 4),
        AppText.bodySmall(
          RoundTimeLabel.format(timer.elapsedAt(DateTime.now())),
          color: color,
          fontWeight: FontWeight.bold,
        ),
      ],
    );
  }
}
