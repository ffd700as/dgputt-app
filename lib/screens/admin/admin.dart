import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dgputt/screens/admin/components/new_users.dart';
import 'package:dgputt/screens/admin/components/request_card.dart';
import 'package:dgputt/screens/admin/components/sponsor_clicks_card.dart';
import 'package:dgputt/screens/admin/head2head/head_to_head.dart';
import 'package:dgputt/screens/admin/components/station_formats_admin.dart';
import 'package:dgputt/screens/more/components/list_header.dart';
import 'package:dgputt/screens/more/components/more_tile.dart';
import 'package:dgputt/screens/admin/global_stats/global_numbers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class Admin extends StatelessWidget {
  const Admin({super.key});

  @override
  Widget build(BuildContext context) {
    final Stream<DocumentSnapshot<Map<String, dynamic>>>
    kastkulturClicksStream = FirebaseFirestore.instance
        .collection('ShopClicks')
        .doc('kastkultur')
        .snapshots();

    final Stream<DocumentSnapshot<Map<String, dynamic>>>
    aceshopShopClicksStream = FirebaseFirestore.instance
        .collection('ShopClicks')
        .doc('aceshop')
        .snapshots();

    return Scaffold(
      appBar: AppBar(title: AppText.heading2('Ctrl Freak Central')),
      body: Padding(
        padding: const EdgeInsets.all(8.0),
        child: ListView(
          children: [
            const ListHeader(text: 'Dashboard'),
            MoreTile(
              color: Colors.pink,
              leading: Icon(
                Icons.numbers,
                size: 20,
                color: context.appColors.onSecondary,
              ),
              title: 'Bruksdata',
              trailing: Icons.adaptive.arrow_forward,
              press: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const GlobalNumbers()),
                );
              },
            ),
            const NewUsers(),
            RequestsCard(
              dbRef: 'DeleteRequests',
              leading: Icons.delete,
              leadingColor: context.appColors.error,
              title: 'Delete Requests',
            ),
            const VerticalGap.small(),
            const ListHeader(text: 'Sponsors'),
            SponsorClicksCard(
              sponsorClicksStream: kastkulturClicksStream,
              imgSrc: 'assets/images/kastkultur.png',
              title: 'KastKultur clicks',
            ),
            SponsorClicksCard(
              sponsorClicksStream: aceshopShopClicksStream,
              imgSrc: 'assets/images/dgp_logo.png',
              title: 'Aceshop clicks',
            ),
            const VerticalGap.small(),
            const ListHeader(text: 'New Features'),
            MoreTile(
              color: Colors.indigo,
              leading: Icon(
                Icons.group,
                size: 20,
                color: context.appColors.onSecondary,
              ),
              title: 'Head2Head',
              trailing: Icons.adaptive.arrow_forward,
              press: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const HeadToHead()),
                );
              },
            ),
            MoreTile(
              color: Colors.teal,
              leading: Icon(
                Icons.tune,
                size: 20,
                color: context.appColors.onSecondary,
              ),
              title: 'Create Station Formats',
              trailing: Icons.adaptive.arrow_forward,
              press: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const StationFormatsAdmin(),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
