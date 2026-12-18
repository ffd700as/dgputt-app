import 'package:url_launcher/url_launcher.dart';

dynamic openUrl(String url) async {
  final Uri parsedUrl = Uri.parse(url);
  if (await canLaunchUrl(parsedUrl)) {
    await launchUrl(
      parsedUrl,
      mode: LaunchMode.externalApplication,
      webOnlyWindowName: "_blank",
    );
  } else {
    throw 'Could not launch $url';
  }
}
