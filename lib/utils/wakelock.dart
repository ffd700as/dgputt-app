import 'package:wakelock_plus/wakelock_plus.dart';

initWakelock() async {
  await WakelockPlus.enable();
}
