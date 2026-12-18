import 'package:dgputt/design_system/app_button.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class InfoTile extends StatelessWidget {
  final bool? moreView;
  const InfoTile({super.key, this.moreView});

  @override
  Widget build(BuildContext context) {
    List<Uri> urls = [
      Uri.parse('https://dgputt.app/#/privacy-policy'),
      Uri.parse(
        'https://www.apple.com/legal/internet-services/itunes/dev/stdeula/',
      ),
    ];

    openUrl(int index) async {
      if (await canLaunchUrl(urls[index])) {
        await launchUrl(
          urls[index],
          mode: LaunchMode.externalApplication,
          webOnlyWindowName: "_blank",
        );
      } else {
        throw 'Could not launch ${urls[index]}';
      }
    }

    return ExpansionTile(
      childrenPadding: const EdgeInsets.all(20),
      leading: Container(
        height: 30,
        width: 30,
        decoration: BoxDecoration(
          color: context.appColors.secondary,
          borderRadius: BorderRadius.circular(5),
        ),
        child: Icon(Icons.info, size: 20, color: context.appColors.onSecondary),
      ),
      title: AppText.body('Auto-renewing subscription', context: context),
      children: [
        AppText.body(
          'Use dgputt for free with unlimited access to five drills.\nYou may also purchase an auto-renewing subscription to access all drills, an advanced view of your putting progress, the ability to create Leagues and the ability to create custom Tags.\n\n• Auto-renewable subscription, either monthly or annually.\n• 1 month (\$2.49) and 1 year (\$20.99) durations.\n• Your subscription will be charged to your iTunes account at confirmation of purchase. It will automatically renew (at the duration selected) unless auto-renew is turned off at least 24 hours before the end of the current period.\n• Current subscription may not be canceled during the active subscription period; however, you can manage your subscription and/or turn off auto-renewal by visiting your iTunes Account Settings after purchase.',
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            AppButton.text(
              label: 'Privacy Policy',
              onPressed: () {
                openUrl(0);
              },
            ),
            AppButton.text(
              label: 'Terms of Use',
              onPressed: () {
                openUrl(1);
              },
            ),
          ],
        ),
      ],
    );
  }
}
