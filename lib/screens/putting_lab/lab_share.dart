import 'package:dgputt/components/games/share/share_card_data.dart';
import 'package:dgputt/components/games/share/share_sheet.dart';
import 'package:dgputt/providers/profile_provider.dart';
import 'package:dgputt/services/countries/countries.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Opens the share sheet with a card for something from Putting Lab. Nothing
/// is shared until the player picks where to.
Future<void> shareFromLab(
  BuildContext context, {
  required String subject,
  required String score,
  String? unit,
  required String headline,
  required ShareStat stat,
  required ShareStat secondStat,
  required DateTime date,
}) => ShareSheet.forData(
  context,
  data: ShareCardData(
    gameKey: 'puttinglab',
    title: 'Putting Lab',
    iconData: Icons.science,
    scoreSubtitle: subject,
    score: score,
    scoreUnit: unit,
    highlight: headline,
    stat: stat,
    secondaryStat: secondStat,
    flag: getCountryFlag(context.read<ProfileProvider>().country ?? ''),
    date: date,
  ),
);
