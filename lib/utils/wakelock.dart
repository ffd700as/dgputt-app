import 'package:wakelock_plus/wakelock_plus.dart';

dynamic initWakelock() async {
  await WakelockPlus.enable();
}
