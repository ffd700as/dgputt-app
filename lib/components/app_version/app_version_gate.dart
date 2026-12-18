import 'package:dgputt/services/app_version/app_version_service.dart';
import 'package:dgputt/utils/launch_url.dart';
import 'package:material_ui/material_ui.dart';

/// Shows a blocking "update required" screen when the installed version is
/// older than the minimum in `/_appConfig`. Checks at start and every time the
/// app comes back to the foreground.
class AppVersionGate extends StatefulWidget {
  const AppVersionGate({super.key, required this.child});

  final Widget child;

  @override
  State<AppVersionGate> createState() => _AppVersionGateState();
}

class _AppVersionGateState extends State<AppVersionGate>
    with WidgetsBindingObserver {
  final AppVersionService _service = const AppVersionService();
  AppVersionStatus _status = AppVersionStatus.ok;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    final AppVersionStatus status = await _service.check();
    if (!mounted) return;
    if (status.updateRequired != _status.updateRequired) {
      setState(() => _status = status);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_status.updateRequired) return widget.child;
    return _UpdateRequiredScreen(storeUrl: _status.storeUrl);
  }
}

class _UpdateRequiredScreen extends StatelessWidget {
  const _UpdateRequiredScreen({required this.storeUrl});

  final String? storeUrl;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surface,
      child: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  Icons.system_update,
                  size: 64,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(height: 24),
                Text(
                  'Update required',
                  style: theme.textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Text(
                  'This version of dgputt is no longer supported. '
                  'Please update to the latest version to continue.',
                  style: theme.textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                if (storeUrl != null) ...<Widget>[
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: () => openUrl(storeUrl!),
                    child: const Text('Update'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
