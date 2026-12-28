import 'package:dgputt/components/pdga_number_link.dart';
import 'package:dgputt/models/league_player_rating.dart';
import 'package:dgputt/screens/league/views/league/views/players/components/player_rating_tile.dart';
import 'package:dgputt/theme/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pump(WidgetTester t, LeaguePlayerRating player) => t.pumpWidget(
    MaterialApp(
      theme: theme(t.view),
      home: Scaffold(body: PlayerRatingTile(player: player)),
    ),
  );

  testWidgets('shows the name, PDGA number, rating and matches', (t) async {
    await pump(
      t,
      const LeaguePlayerRating(
        uid: 'a',
        displayName: 'Ola',
        rating: 1590,
        ratedMatches: 33,
        pdgaNumber: '75412',
      ),
    );
    for (final String text in ['Ola', '#75412', '1590', '33 matches']) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
  });

  testWidgets('shortens a long name to keep everything on one line', (t) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await pump(
      t,
      const LeaguePlayerRating(
        uid: 'a',
        displayName: 'A very long display name that cannot fit',
        rating: 1590,
        ratedMatches: 1,
        pdgaNumber: '275412',
      ),
    );
    expect(t.takeException(), isNull);
    expect(find.text('1 match'), findsOneWidget);
    expect(
      t.getCenter(find.byType(PdgaNumberLink)).dy,
      closeTo(t.getCenter(find.textContaining('A very long')).dy, 2),
    );
  });

  testWidgets('lines the names and PDGA numbers up under their headers', (
    t,
  ) async {
    LeaguePlayerRating player(String pdgaNumber, int matches) =>
        LeaguePlayerRating(
          uid: pdgaNumber,
          displayName: 'Ola',
          rating: 1590,
          ratedMatches: matches,
          pdgaNumber: pdgaNumber,
        );
    await t.pumpWidget(
      MaterialApp(
        theme: theme(t.view),
        home: Scaffold(
          body: Column(
            children: [
              const PlayerRatingHeaderRow(),
              PlayerRatingTile(player: player('7541', 5)),
              PlayerRatingTile(player: player('275412', 133)),
            ],
          ),
        ),
      ),
    );
    final double header = t.getTopRight(find.text('PDGA')).dx;
    final double name = t.getTopLeft(find.text('Player')).dx;
    for (int i = 0; i < 2; i++) {
      expect(t.getTopLeft(find.text('Ola').at(i)).dx, closeTo(name, 2));
      expect(
        t.getTopRight(find.byType(PdgaNumberLink).at(i)).dx,
        closeTo(header, 2),
      );
    }
  });

  testWidgets('leaves out what the profile does not have', (t) async {
    await pump(
      t,
      const LeaguePlayerRating(
        uid: 'a',
        displayName: 'Ola',
        rating: null,
        ratedMatches: 0,
      ),
    );
    expect(find.text('Ola'), findsOneWidget);
    expect(find.text('Unrated'), findsOneWidget);
    expect(find.byType(PdgaNumberLink), findsNothing);
  });
}
