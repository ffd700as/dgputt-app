import 'package:flutter/material.dart';
import 'package:dgputt/models/environment.dart';

class EnvironmentProvider with ChangeNotifier {
  final Environment environment;

  EnvironmentProvider({required this.environment});
  Environment get currentEnv => environment;
}
