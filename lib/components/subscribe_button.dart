import 'package:dgputt/models/entitlement.dart';
import 'package:dgputt/providers/revenuecat_provider.dart';
import 'package:dgputt/screens/paywall/subscribe_body.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class SubscribeButton extends StatefulWidget {
  const SubscribeButton({super.key});

  @override
  State<SubscribeButton> createState() => _SubscribeButtonState();
}

class _SubscribeButtonState extends State<SubscribeButton> {
  @override
  void initState() {
    super.initState();
    Provider.of<RevenueCatProvider>(
      context,
      listen: false,
    ).updatePurchaserStatus();
  }

  @override
  Widget build(BuildContext context) {
    final entitlement = Provider.of<RevenueCatProvider>(context).entitlement;
    return entitlement == Entitlement.fullAccess
        ? Container()
        : const SubscribeBody(onlyButton: true);
  }
}
