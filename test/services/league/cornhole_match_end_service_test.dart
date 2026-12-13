import 'package:dgputt/services/league/cornhole_match_end_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  CornholeMatchEnd? resolve(
    int p1,
    int p2, {
    bool drawsAllowed = false,
    bool winByTwo = false,
    bool suddenDeath = false,
    int? maxSets,
    int completedSets = 0,
  }) => CornholeMatchEndService.resolve(
    player1Score: p1,
    player2Score: p2,
    pointsToWin: 11,
    drawsAllowed: drawsAllowed,
    winByTwo: winByTwo,
    suddenDeath: suddenDeath,
    maxSets: maxSets,
    completedSets: completedSets,
  );

  group('without draws', () {
    test('first past the points to win takes the match', () {
      expect(resolve(11, 9), CornholeMatchEnd.player1);
      expect(resolve(8, 12), CornholeMatchEnd.player2);
    });

    test('level at the points to win plays on', () {
      expect(resolve(11, 11), isNull);
      expect(resolve(12, 12), isNull);
    });

    test('under the points to win plays on', () {
      expect(resolve(10, 7), isNull);
    });

    test('win by two needs a two point lead', () {
      expect(resolve(12, 11, winByTwo: true), isNull);
      expect(resolve(13, 11, winByTwo: true), CornholeMatchEnd.player1);
    });

    test('level at max sets plays on', () {
      expect(resolve(6, 6, maxSets: 4, completedSets: 4), isNull);
      expect(
        resolve(7, 6, maxSets: 4, completedSets: 4),
        CornholeMatchEnd.player1,
      );
    });
  });

  group('with draws', () {
    test('level at the points to win is a draw', () {
      expect(resolve(11, 11, drawsAllowed: true), CornholeMatchEnd.draw);
      expect(resolve(12, 12, drawsAllowed: true), CornholeMatchEnd.draw);
    });

    test('level under the points to win plays on', () {
      expect(resolve(9, 9, drawsAllowed: true), isNull);
    });

    test('a lead past the points to win still wins', () {
      expect(resolve(12, 11, drawsAllowed: true), CornholeMatchEnd.player1);
    });

    test('with win by two, a one point lead plays on and level draws', () {
      expect(resolve(12, 11, drawsAllowed: true, winByTwo: true), isNull);
      expect(
        resolve(13, 13, drawsAllowed: true, winByTwo: true),
        CornholeMatchEnd.draw,
      );
    });

    test('level at max sets is a draw', () {
      expect(
        resolve(6, 6, drawsAllowed: true, maxSets: 4, completedSets: 4),
        CornholeMatchEnd.draw,
      );
    });
  });

  test('sudden death ends on any lead', () {
    expect(resolve(3, 2, suddenDeath: true), CornholeMatchEnd.player1);
    expect(resolve(3, 3, suddenDeath: true), isNull);
  });
}
