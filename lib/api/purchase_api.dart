import 'package:dgputt/components/error_snackbar.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import 'dart:io' show Platform;

class PurchaseApi {
  static Future init() async {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    await Purchases.setLogLevel(LogLevel.info);
    if (Platform.isAndroid) {
      await Purchases.configure(
        PurchasesConfiguration('goog_gJDTLwFTBKcLdArMBohfzXCfnSw')
          ..appUserID = uid,
      );
    } else if (Platform.isIOS) {
      await Purchases.configure(
        PurchasesConfiguration('appl_frRmWAZZtFrbFqNXNRgRoxZAvPN')
          ..appUserID = uid,
      );
    }
    final String appUserId = await Purchases.appUserID;

    if (kDebugMode) {
      print('RevenueCat initialized. appUserId: $appUserId');
    }
  }

  static Future<List<Offering>> fetchOffers() async {
    try {
      final Offerings offerings = await Purchases.getOfferings();
      final Offering? currentOffering = offerings.current;

      return currentOffering == null ? [] : [currentOffering];
    } on PlatformException catch (e) {
      if (kDebugMode) {
        print(e);
      }
      return [];
    }
  }

  static Future<bool> purchasePackage(
    Package package,
    BuildContext context,
  ) async {
    try {
      await Purchases.purchase(PurchaseParams.package(package));
      return true;
    } on PlatformException catch (e) {
      final errorCode = PurchasesErrorHelper.getErrorCode(e);
      if (errorCode == PurchasesErrorCode.purchaseCancelledError) {
        return false;
      }
      if (context.mounted) {
        showErrorSnackbar(
          'An error occured',
          e.message ?? e.toString(),
          context,
        );
      }
      return false;
    } catch (e) {
      if (context.mounted) {
        showErrorSnackbar('An error occured', e.toString(), context);
      }
      return false;
    }
  }
}
