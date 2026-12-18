import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/theme/theme.dart';
import 'package:material_ui/material_ui.dart';

/// Shown instead of the real app when startup fails before [runApp].
///
/// Without Firebase the app cannot do anything useful, but a visible error
/// with a retry beats the alternative: the native splash stays up forever,
/// which users report as "the app freezes on the splash screen". Crashlytics
/// is not installed this early, so the error is also printed for logcat.
class StartupFailureApp extends StatelessWidget {
  const StartupFailureApp({
    super.key,
    required this.error,
    required this.onRetry,
  });

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final view = View.of(context);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'dgputt',
      theme: buildAppTheme(Brightness.light, view),
      darkTheme: buildAppTheme(Brightness.dark, view),
      home: Builder(
        builder: (context) => Scaffold(
          backgroundColor: context.appColors.background,
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    Icons.error_outline,
                    size: 56,
                    color: context.appColors.error,
                  ),
                  const SizedBox(height: 16),
                  AppText.heading2(
                    'dgputt could not start',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  AppText.body(
                    'Something went wrong while starting the app. '
                    'Please try again. If it keeps happening, reinstall '
                    'the app from the store.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  AppText.bodySmall(
                    '$error',
                    textAlign: TextAlign.center,
                    color: context.appColors.textMuted,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 24),
                  AppButton.primary(label: 'Try again', onPressed: onRetry),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
