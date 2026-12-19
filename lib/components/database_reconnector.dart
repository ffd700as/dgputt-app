import 'dart:async';

import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/services/database_reconnect_policy.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Renews the Realtime Database connection when the app comes back after a
/// while in the background, so live screens do not keep showing old data.
class DatabaseReconnector extends StatefulWidget {
  const DatabaseReconnector({super.key, required this.child});

  final Widget child;

  @override
  State<DatabaseReconnector> createState() => _DatabaseReconnectorState();
}

class _DatabaseReconnectorState extends State<DatabaseReconnector>
    with WidgetsBindingObserver {
  final DatabaseReconnectPolicy _policy = DatabaseReconnectPolicy();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _policy.appLeft();
    } else if (state == AppLifecycleState.resumed) {
      final bool saving = context.read<LeagueEventProvider>().isSaving;
      if (_policy.appReturned(saving: saving)) unawaited(_reconnect());
    }
  }

  Future<void> _reconnect() async {
    final FirebaseDatabase database = FirebaseDatabase.instance;
    try {
      // Writes still waiting are kept and sent once online again.
      await database.goOffline();
    } catch (error, stack) {
      await FirebaseCrashlytics.instance.recordError(error, stack);
    } finally {
      await database.goOnline();
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
