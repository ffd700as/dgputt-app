import 'package:material_ui/material_ui.dart';

/// Global navigator key for accessing navigation outside the widget tree
/// (e.g., from providers, quick actions, or deep link handlers).
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
