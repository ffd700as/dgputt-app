import 'dart:io';

import 'package:dgputt/api/purchase_api.dart';
import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/screens/paywall/info_tile.dart';
import 'package:dgputt/root.dart';
import 'package:material_ui/material_ui.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class SubscribeBody extends StatefulWidget {
  final bool onlyButton;
  const SubscribeBody({super.key, required this.onlyButton});

  @override
  SubscribeBodyState createState() => SubscribeBodyState();
}

class SubscribeBodyState extends State<SubscribeBody> {
  Future fetchOffers() async {
    final offerings = await PurchaseApi.fetchOffers();

    if (offerings.isEmpty) {
      if (!mounted) return;
      showErrorSnackbar(
        'No Plans Found',
        'Please check your Internet connection.',
        context,
      );
    } else {
      if (!mounted) return;
      final packages = offerings
          .map((offer) => offer.availablePackages)
          .expand((pair) => pair)
          .toList();
      bottomSheetScrollcontrolled(
        context: context,
        height: 0.8,
        header: "Choose a Plan",
        content: [
          PaywallWidget(
            packages: packages,
            onClickedPackage: (package) async {
              await PurchaseApi.purchasePackage(package, context);
              if (!mounted) return;
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (_) => const Root()),
                (route) => false,
              );
            },
          ),
        ],
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 0),
        child: Column(
          children: [
            !widget.onlyButton
                ? Column(
                    children: [
                      AppText.body(
                        'Thanks for using dgputt! Upgrade to unlock:',
                        textAlign: TextAlign.center,
                      ),
                      const VerticalGap.small(),
                      AppText.body(
                        '• All drills\n• Long‑term progress insights\n• Create matches\n• Create and manage leagues\n• League leaderboards and Stats\n• Track putts during rounds',
                        textAlign: TextAlign.left,
                        fontWeight: FontWeight.bold,
                      ),
                      const VerticalGap.medium(),
                    ],
                  )
                : Container(),
            AppButton.primary(
              onPressed: fetchOffers,
              label: 'See Plans & Pricing',
            ),
          ],
        ),
      ),
    );
  }
}

class PaywallWidget extends StatefulWidget {
  final List<Package>? packages;
  final ValueChanged<Package>? onClickedPackage;
  const PaywallWidget({super.key, this.packages, this.onClickedPackage});

  @override
  PaywallWidgetState createState() => PaywallWidgetState();
}

class PaywallWidgetState extends State<PaywallWidget> {
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    decoration: BoxDecoration(
      color: context.appColors.background,
      borderRadius: const BorderRadius.only(
        topLeft: Radius.circular(20),
        topRight: Radius.circular(20),
      ),
    ),
    child: SingleChildScrollView(
      child: Column(
        children: [
          Platform.isIOS ? const InfoTile(moreView: false) : Container(),
          Padding(padding: const EdgeInsets.all(8.0), child: buildPackages()),
        ],
      ),
    ),
  );

  Widget buildPackages() => ListView.builder(
    shrinkWrap: true,
    primary: false,
    itemCount: widget.packages!.length,
    itemBuilder: (context, index) {
      final package = widget.packages![index];
      final bool isAnnual = index == 1; // fallback labeling if two packages
      final String cadenceLabel = isAnnual ? 'ANNUAL' : 'MONTHLY';
      final String perLabel = isAnnual ? 'year' : 'month';

      return Card(
        elevation: 1,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.symmetric(vertical: 6),
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              AppText.body(cadenceLabel, color: context.appColors.textMuted),
              const VerticalGap.small(),
              AppText.body('${package.storeProduct.priceString}/$perLabel'),
              const VerticalGap.small(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: context.appColors.successMuted,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: AppText.body(
                  '3‑day free trial',
                  color: context.appColors.success,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const VerticalGap.small(),
              AppText.bodySmall(
                'Then ${package.storeProduct.priceString} per $perLabel. Cancel anytime.',
                color: context.appColors.textMuted,
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AppButton.text(
                    onPressed: () {
                      widget.onClickedPackage!(package);
                    },
                    label: 'Start Free Trial',
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}
