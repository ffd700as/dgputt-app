import 'package:dgputt/components/games/share/share_card_content_preview.dart';
import 'package:dgputt/design_system/app_colors_theme.dart';
import 'package:dgputt/design_system/app_dimensions_theme.dart';
import 'package:dgputt/design_system/app_spacing_theme.dart';
import 'package:dgputt/design_system/app_text_theme.dart';
import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/screens/league/views/event/components/share/league_event_share.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

LeagueEventCardData card({
  String? leagueName,
  int place = 3,
  int hits = 28,
  int putts = 36,
  int? ratingNew = 1509,
  int? ratingDelta = 9,
  String? distanceLabel = '5m-10m',
}) {
  return LeagueEventCardData(
    eventId: 'e1',
    eventTitle: 'Tuesday Night',
    format: EventFormat.stormputt,
    leagueName: leagueName,
    place: place,
    fieldSize: 24,
    hits: hits,
    putts: putts,
    ratingOld: 1500,
    ratingNew: ratingNew,
    ratingDelta: ratingDelta,
    distanceLabel: distanceLabel,
    date: DateTime.utc(2026, 9, 7),
  );
}

Future<void> pumpPreview(
  WidgetTester tester,
  LeagueEventCardData data, {
  Brightness brightness = Brightness.light,
}) async {
  final base = ThemeData(brightness: brightness);
  final theme = base.copyWith(
    extensions: <ThemeExtension<dynamic>>[
      brightness == Brightness.dark
          ? AppColorsTheme.dark()
          : AppColorsTheme.light(),
      AppTextTheme.fromTextTheme(base.textTheme),
      AppSpacingTheme.standard(),
      AppDimensionsTheme.main(tester.view),
    ],
  );
  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 340,
            child: ShareCardContentPreview(
              data: buildLeagueEventShareData(data),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('draws the same block the shared image draws', (tester) async {
    await pumpPreview(tester, card());

    // The figure and its ordinal are drawn as separate runs, at different
    // sizes, so they are two Texts rather than one.
    expect(find.text('3'), findsOneWidget);
    expect(find.text('rd'), findsOneWidget);
    expect(find.text('78%'), findsOneWidget);
    expect(find.text('TUESDAY NIGHT'), findsOneWidget);
    expect(find.text('STORMPUTT LEAGUE'), findsOneWidget);
    expect(find.text('HITS'), findsOneWidget);
    expect(find.text('PUTTING LEAGUE'), findsOneWidget);
    expect(find.text('NEW RATING'), findsOneWidget);
    expect(find.text('1509'), findsOneWidget);
    expect(find.text('(+9)'), findsOneWidget);
    expect(find.text('RANGE'), findsOneWidget);
    expect(find.text('5m-10m'), findsOneWidget);
    expect(find.byIcon(Icons.emoji_events), findsOneWidget);
  });

  testWidgets('titles the card with the league when it has a name', (
    tester,
  ) async {
    await pumpPreview(tester, card(leagueName: 'Stormkast Putteliga'));

    expect(find.text('STORMKAST PUTTELIGA'), findsOneWidget);
    // The event's own name sits under the league that ran it.
    expect(find.text('TUESDAY NIGHT'), findsOneWidget);
  });

  testWidgets('carries no shell chrome of its own', (tester) async {
    await pumpPreview(tester, card());

    // The border, brand mark, flag, @dgputt and date belong to the shell that
    // sharing wraps around this block, not to the block itself.
    expect(find.text('@dgputt'), findsNothing);
    expect(find.text('7 Sep 2026'), findsNothing);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('reads the same in dark mode', (tester) async {
    await pumpPreview(tester, card(), brightness: Brightness.dark);

    // The palette is locked to light inside the preview, so a dark-themed app
    // cannot leave the block unreadable.
    expect(find.text('3'), findsOneWidget);
    expect(find.text('PUTTING LEAGUE'), findsOneWidget);
  });

  testWidgets('an unrated event drops the rating stat, keeps the range', (
    tester,
  ) async {
    await pumpPreview(tester, card(ratingNew: null, ratingDelta: null));

    expect(find.text('NEW RATING'), findsNothing);
    expect(find.text('RANGE'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('a loss shows a negative swing', (tester) async {
    await pumpPreview(tester, card(ratingNew: 1491, ratingDelta: -9));

    expect(find.text('1491'), findsOneWidget);
    expect(find.text('(-9)'), findsOneWidget);
  });
}
