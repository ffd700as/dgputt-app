import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/constants/constants.dart';
import 'package:dgputt/models/entitlement.dart';
import 'package:dgputt/providers/revenuecat_provider.dart';
import 'package:dgputt/screens/more/components/more_tile.dart';
import 'package:dgputt/screens/more/components/list_header.dart';
import 'package:dgputt/screens/more/news/news_view.dart';
import 'package:dgputt/utils/launch_url.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/app_text.dart';

class MoreView extends StatefulWidget {
  const MoreView({super.key});

  @override
  State<MoreView> createState() => _MoreViewState();
}

class _MoreViewState extends State<MoreView> {
  String uid = FirebaseAuth.instance.currentUser!.uid;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.appColors.background,
      body: buildMoreView(),
    );
  }

  Padding buildMoreView() {
    final String loc = Platform.localeName;
    final bool hasActiveSubscription =
        context.watch<RevenueCatProvider>().entitlement ==
        Entitlement.fullAccess;

    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: ListView(
        shrinkWrap: true,
        children: [
          loc.endsWith('NO') ? const AceAShop(doc: 'aceshop') : Container(),
          const ListHeader(text: 'Shop dgputt Merch'),
          MoreTile(
            leading: Image.asset(
              'assets/images/kastkultur.png',
              height: 30,
              width: 30,
            ),
            color: context.appColors.onSecondary,
            title: 'KASTKULTUR',
            subtitle: hasActiveSubscription ? '10% off -> DGPUTT10' : null,
            press: () async {
              await openUrl('https://kastkultur.com/collections/dgputt');
              FirebaseFirestore.instance
                  .collection('ShopClicks')
                  .doc('kastkultur')
                  .set({
                    'clicks': FieldValue.increment(1),
                  }, SetOptions(merge: true));
            },
            trailing: Icons.open_in_new,
          ),
          const VerticalGap.medium(),
          const ListHeader(text: 'Blog'),
          MoreTile(
            leading: Icon(
              Icons.newspaper,
              size: 20,
              color: context.appColors.onSecondary,
            ),
            color: kGreenC,
            title: 'Blog',
            press: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const NewsView()),
            ),
            trailing: Icons.adaptive.arrow_forward,
          ),
          const VerticalGap.medium(),
          const ListHeader(text: 'Contact & Support'),
          MoreTile(
            leading: Icon(
              Icons.feedback,
              size: 20,
              color: context.appColors.onPrimary,
            ),
            color: kPrimaryC,
            title: 'Email Support',
            press: () async {
              final PackageInfo info = await PackageInfo.fromPlatform();
              final String appVersion = info.version;
              final String buildNumber = info.buildNumber;

              final String os =
                  '${Platform.operatingSystem} ${Platform.operatingSystemVersion}';
              final String uid = FirebaseAuth.instance.currentUser!.uid;

              final String body =
                  'Hi dgputt team,\n\n'
                  '[Please write your feedback here]\n\n'
                  '---------------\n'
                  'Please do not remove the information below. It helps us troubleshoot your issue.\n\n'
                  'App Information:\n'
                  '$uid\n'
                  'dgputt version $appVersion ($buildNumber)\n'
                  '$os\n'
                  '${Platform.localeName}\n';

              final String encodedSubject = Uri.encodeComponent(
                'Feedback for dgputt App',
              );
              final String encodedBody = Uri.encodeComponent(body);
              final Uri emailUri = Uri.parse(
                'mailto:contact@dgputt.app'
                '?cc=atle@dgputt.app,erlend@dgputt.app'
                '&subject=$encodedSubject'
                '&body=$encodedBody',
              );

              try {
                await openUrl(emailUri.toString());
              } catch (_) {
                if (!mounted) return;
                showErrorSnackbar(
                  'Could not open an email app',
                  'Please write to contact@dgputt.app',
                  context,
                );
              }
            },
            trailing: Icons.open_in_new,
          ),
          const VerticalGap.medium(),
          const ListHeader(text: 'Social Media'),
          MoreTile(
            leading: Icon(
              Icons.facebook,
              size: 20,
              color: context.appColors.onSecondary,
            ),
            color: kFacebookC,
            title: 'Facebook',
            press: () => openUrl('https://www.facebook.com/dgputt/'),
            trailing: Icons.open_in_new,
          ),
          MoreTile(
            leading: Icon(
              Icons.camera_alt,
              size: 20,
              color: context.appColors.onSecondary,
            ),
            color: kInstaC,
            title: 'Instagram',
            press: () => openUrl('https://www.instagram.com/dgputt/'),
            trailing: Icons.open_in_new,
          ),
        ],
      ),
    );
  }
}

class AceAShop extends StatelessWidget {
  final String doc;
  const AceAShop({super.key, required this.doc});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const ListHeader(text: 'Kjøp puttere'),
        Card(
          child: ListTile(
            minLeadingWidth: 0,
            leading: Container(
              height: 30,
              width: 30,
              decoration: BoxDecoration(
                color: context.appColors.textPrimary,
                borderRadius: BorderRadius.circular(5),
              ),
              child: Icon(
                Icons.storefront,
                color: context.appColors.surface,
                size: 20,
              ),
            ),
            onTap: () async {
              await openUrl(
                'https://aceshop.no/categories/dgputt-putter-pakker',
              );
              FirebaseFirestore.instance.collection('ShopClicks').doc(doc).set({
                'clicks': FieldValue.increment(1),
              }, SetOptions(merge: true));
            },
            title: AppText.body('Aceshop', context: context),
            trailing: const Icon(Icons.open_in_new, size: 20),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 8.0),
          child: Text(
            'Kjøp dgputt Putter Pakker hos vår samarbeidspartner Aceshop!',
            style: context.appText.bodySmall.copyWith(
              color: context.appColors.textPrimary.withValues(alpha: 0.69),
            ),
          ),
        ),
        const VerticalGap.medium(),
      ],
    );
  }
}
