import 'dart:async';

import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:material_ui/material_ui.dart';

/// Tells the user that live data on this screen may be old, once the
/// database has been out of reach for [delay]. Takes no space otherwise.
///
/// Only for screens that listen to the database: without a listener the
/// client may disconnect on its own when idle.
class OfflineBanner extends StatefulWidget {
  const OfflineBanner({
    super.key,
    this.connected,
    this.delay = const Duration(seconds: 5),
  });

  /// Connection changes; the database's own by default.
  final Stream<bool>? connected;
  final Duration delay;

  @override
  State<OfflineBanner> createState() => _OfflineBannerState();
}

class _OfflineBannerState extends State<OfflineBanner> {
  StreamSubscription<bool>? _subscription;
  Timer? _timer;
  bool _offline = false;

  @override
  void initState() {
    super.initState();
    final Stream<bool> connected =
        widget.connected ??
        FirebaseDatabase.instance
            .ref('.info/connected')
            .onValue
            .map((DatabaseEvent event) => event.snapshot.value == true);
    _subscription = connected.listen(_onConnection, onError: (Object _) {});
  }

  void _onConnection(bool connected) {
    if (connected) {
      _timer?.cancel();
      _timer = null;
      if (_offline) setState(() => _offline = false);
      return;
    }
    if (_offline) return;
    _timer ??= Timer(widget.delay, () {
      _timer = null;
      if (mounted) setState(() => _offline = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_offline) return const SizedBox.shrink();
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: context.appDimensions.paddingCard,
        color: context.appColors.warning.withValues(alpha: 0.15),
        child: Row(
          children: [
            Icon(Icons.cloud_off, color: context.appColors.warning),
            const HorizontalGap.small(),
            Expanded(
              child: AppText.bodySmall('Offline. Scores may be out of date.'),
            ),
          ],
        ),
      ),
    );
  }
}
