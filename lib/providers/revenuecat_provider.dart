import 'package:dgputt/models/entitlement.dart';
import 'package:material_ui/material_ui.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

class RevenueCatProvider extends ChangeNotifier {
  RevenueCatProvider() {
    init();
  }

  Entitlement _entitlement = Entitlement.free;
  Entitlement get entitlement => _entitlement;

  Future updatePurchaserStatus() async {
    final CustomerInfo customerInfo = await Purchases.getCustomerInfo();
    final List<EntitlementInfo> entitlements = customerInfo
        .entitlements
        .active
        .values
        .toList();

    _entitlement = entitlements.isEmpty
        ? Entitlement.free
        : Entitlement.fullAccess;
    notifyListeners();
  }

  Future init() async {
    Purchases.addCustomerInfoUpdateListener((purchaserInfo) async {
      await updatePurchaserStatus();
    });
  }
}
