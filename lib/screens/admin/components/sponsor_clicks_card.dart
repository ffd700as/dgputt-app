import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_text.dart';

class SponsorClicksCard extends StatelessWidget {
  final Stream<DocumentSnapshot<Map<String, dynamic>>> sponsorClicksStream;
  final String imgSrc, title;

  const SponsorClicksCard({
    super.key,
    required this.sponsorClicksStream,
    required this.imgSrc,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: sponsorClicksStream,
      builder: (context, snapshot) {
        if (snapshot.hasData && snapshot.data!.data() != null) {
          int clicks = snapshot.data!.data()!['clicks'];
          return Card(
            child: ListTile(
              leading: Image.asset(imgSrc, height: 30),
              title: Text(title),
              trailing: AppText.body(
                clicks.toString(),
                fontWeight: FontWeight.bold,
              ),
            ),
          );
        } else if (snapshot.hasError) {
          return Text('Error: ${snapshot.error}');
        }
        return Container();
      },
    );
  }
}
