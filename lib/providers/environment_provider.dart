import 'package:material_ui/material_ui.dart';
import 'package:dgputt/models/environment.dart';

class EnvironmentProvider with ChangeNotifier {
  final Environment environment;

  EnvironmentProvider({required this.environment});
  Environment get currentEnv => environment;
}
