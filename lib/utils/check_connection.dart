import 'package:dgputt/components/no_internet_dialog.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:internet_connection_checker_plus/internet_connection_checker_plus.dart';

Future<void> checkConnection(BuildContext context) async {
  final bool isConnected = await InternetConnection().hasInternetAccess;
  if (isConnected == false) {
    if (context.mounted) {
      showNoInternetDialog(context);
    }
  }
  if (kDebugMode) {
    print('Internet connection: ${await InternetConnection().internetStatus}');
  }
}
