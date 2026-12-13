import 'package:dgputt/components/games/share/share_card.dart';
import 'package:dgputt/design_system/app_icons.dart';
import 'package:dgputt/screens/compete/matches/widgets/compete_match_result_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  CompeteMatchResultData result({
    String gameLabel = 'Cornhole',
    int player1Score = 11,
    int player2Score = 7,
    bool isDraw = false,
    CompeteMatchPlayerRatingChange? player1Rating,
  }) {
    return CompeteMatchResultData(
      gameLabel: gameLabel,
      isRated: true,
      isDraw: isDraw,
      winnerName: isDraw ? '' : (player1Score > player2Score ? 'Atle' : 'Sam'),
      isFinalized: true,
      player1: CompeteMatchPlayerResult(
        uid: 'uid-atle',
        displayName: 'Atle',
        score: player1Score,
        isWinner: !isDraw && player1Score > player2Score,
        ratingChange: player1Rating,
      ),
      player2: CompeteMatchPlayerResult(
        uid: 'uid-sam',
        displayName: 'Sam',
        score: player2Score,
        isWinner: !isDraw && player2Score > player1Score,
      ),
    );
  }

  group('the match card', () {
    test('carries the crossed swords, not the game glyph', () {
      final data = buildCompeteMatchShareData(
        result: result(),
        viewerUid: 'uid-atle',
      );
      expect(data.iconAsset, AppIcons.match);
      // The accent still comes from the game, so a cornhole match looks like
      // cornhole.
      expect(data.gameKey, 'cornhole');
      expect(data.title, 'Cornhole Match');
    });

    test('brands the badge instead of claiming an achievement', () {
      final data = buildCompeteMatchShareData(
        result: result(),
        viewerUid: 'uid-atle',
      );
      expect(data.highlight, 'DGPUTT MATCHES');
    });

    test('leads with the viewer, whichever side they played', () {
      final winner = buildCompeteMatchShareData(
        result: result(),
        viewerUid: 'uid-atle',
      );
      expect(winner.score, '11-7');
      expect(winner.scoreSubtitle, 'I BEAT SAM');

      final loser = buildCompeteMatchShareData(
        result: result(),
        viewerUid: 'uid-sam',
      );
      expect(loser.score, '7-11', reason: 'the viewer’s score comes first');
      expect(loser.scoreSubtitle, 'I LOST TO ATLE');
    });

    test('reads sevens the other way round: the lower score wins', () {
      // Sevens is a race to avoid points, so 0-8 is a win for the 0.
      final data = buildCompeteMatchShareData(
        result: result(gameLabel: 'Sevens', player1Score: 0, player2Score: 8),
        viewerUid: 'uid-atle',
      );
      expect(data.score, '0-8');
      expect(data.scoreSubtitle, 'I BEAT SAM');

      final loser = buildCompeteMatchShareData(
        result: result(gameLabel: 'Sevens', player1Score: 0, player2Score: 8),
        viewerUid: 'uid-sam',
      );
      expect(loser.score, '8-0');
      expect(loser.scoreSubtitle, 'I LOST TO ATLE');
    });

    test('follows the printed score, not a stored winner that disagrees', () {
      // A stored winner flag that contradicts the scoreline loses to the
      // scoreline: it is what the reader checks. (Cornhole here, so the
      // direction itself isn't what's under test - see the sevens case.)
      final data = buildCompeteMatchShareData(
        result: const CompeteMatchResultData(
          gameLabel: 'Cornhole',
          isRated: true,
          isDraw: false,
          winnerName: 'Atle',
          isFinalized: true,
          player1: CompeteMatchPlayerResult(
            uid: 'uid-atle',
            displayName: 'Atle',
            score: 0,
            isWinner: true,
          ),
          player2: CompeteMatchPlayerResult(
            uid: 'uid-sam',
            displayName: 'Sam',
            score: 8,
            isWinner: false,
          ),
        ),
        viewerUid: 'uid-atle',
      );

      expect(data.score, '0-8');
      expect(data.scoreSubtitle, 'I LOST TO SAM');
    });

    test('names the higher score as winner for a non-player viewer', () {
      final data = buildCompeteMatchShareData(
        result: result(player1Score: 3, player2Score: 9),
        viewerUid: 'uid-td',
      );
      expect(data.score, '3-9');
      expect(data.scoreSubtitle, 'SAM WON');
    });

    test('a level score still honours a recorded winner (forfeit)', () {
      final data = buildCompeteMatchShareData(
        result: const CompeteMatchResultData(
          gameLabel: 'Cornhole',
          isRated: true,
          isDraw: false,
          winnerName: 'Sam',
          isFinalized: true,
          player1: CompeteMatchPlayerResult(
            uid: 'uid-atle',
            displayName: 'Atle',
            score: 5,
            isWinner: false,
          ),
          player2: CompeteMatchPlayerResult(
            uid: 'uid-sam',
            displayName: 'Sam',
            score: 5,
            isWinner: true,
          ),
        ),
        viewerUid: 'uid-atle',
      );
      expect(data.scoreSubtitle, 'I LOST TO SAM');
    });

    test('names a draw without a winner', () {
      final data = buildCompeteMatchShareData(
        result: result(player1Score: 9, player2Score: 9, isDraw: true),
        viewerUid: 'uid-atle',
      );
      expect(data.scoreSubtitle, 'I DREW WITH SAM');
    });

    test('falls back to third-person for someone who did not play', () {
      final data = buildCompeteMatchShareData(
        result: result(),
        viewerUid: 'uid-td',
      );
      expect(data.score, '11-7', reason: 'stored order kept');
      expect(data.scoreSubtitle, 'ATLE WON');
      expect(data.stat, isNull, reason: 'no rating of their own to report');
    });

    test('resolves the winner from a stored sevens match by lower score', () {
      // No 'winner' flags on the player nodes, so the parser has to fall back
      // to the scores - and get the direction right.
      final parsed = CompeteMatchResultData.fromMatchMap(
        raw: <dynamic, dynamic>{
          'type': 'sevens',
          'finished': true,
          'player1': {'uid': 'uid-atle', 'displayName': 'Atle', 'score': 0},
          'player2': {'uid': 'uid-sam', 'displayName': 'Sam', 'score': 8},
        },
      );

      expect(parsed.lowerScoreWins, isTrue);
      expect(parsed.player1.isWinner, isTrue, reason: '0 beats 8 in sevens');
      expect(parsed.player2.isWinner, isFalse);
      expect(parsed.winnerName, 'Atle');
    });

    test('a stored cornhole match still goes to the higher score', () {
      final parsed = CompeteMatchResultData.fromMatchMap(
        raw: <dynamic, dynamic>{
          'type': 'cornhole',
          'finished': true,
          'player1': {'uid': 'uid-atle', 'displayName': 'Atle', 'score': 11},
          'player2': {'uid': 'uid-sam', 'displayName': 'Sam', 'score': 7},
        },
      );

      expect(parsed.lowerScoreWins, isFalse);
      expect(parsed.player1.isWinner, isTrue);
      expect(parsed.winnerName, 'Atle');
    });

    test('jyly spans its ladder instead of naming one rung', () {
      // The bug: a jyly match stores a distanceIndex (the handicap max, or
      // whatever the challenge was set up with), and reading it as "the
      // distance played" showed a single rung of a six-rung ladder.
      CompeteMatchResultData jyly({
        String label = 'JYLY',
        String mode = '',
        int? distanceIndex,
      }) => CompeteMatchResultData(
        gameLabel: label,
        gameMode: mode,
        distanceIndex: distanceIndex,
        isRated: true,
        isDraw: false,
        winnerName: 'Atle',
        isFinalized: true,
        player1: const CompeteMatchPlayerResult(
          uid: 'uid-atle',
          displayName: 'Atle',
          score: 571,
          isWinner: true,
        ),
        player2: const CompeteMatchPlayerResult(
          uid: 'uid-sam',
          displayName: 'Sam',
          score: 406,
          isWinner: false,
        ),
      );

      // 4m is rung 0, so normal jyly is 5–10m and long is 10–15m - and a
      // stored distanceIndex must not change that.
      expect(jyly(distanceIndex: 4).ladderSteps(), const [1, 6]);
      expect(jyly(label: 'JYLY Long').ladderSteps(), const [6, 11]);

      // Handicap jyly ends its six steps on the player's own max.
      expect(jyly(mode: 'handicap', distanceIndex: 8).ladderSteps(), const [
        3,
        8,
      ]);
      expect(jyly(mode: 'handicap').ladderSteps(playerMaxIndex: 11), const [
        6,
        11,
      ]);

      // A fixed-distance format has no ladder at all.
      expect(result().ladderSteps(), isNull);
    });

    test('reads the distance off the match map, per player', () {
      final parsed = CompeteMatchResultData.fromMatchMap(
        raw: <dynamic, dynamic>{
          'type': 'cornhole',
          'rated': true,
          'finished': true,
          'distanceIndex': 3,
          'player1': {'uid': 'uid-atle', 'displayName': 'Atle', 'score': 11},
          'player2': {
            'uid': 'uid-sam',
            'displayName': 'Sam',
            'score': 7,
            // A handicap match gives each side its own rung.
            'distanceIndex': 5,
          },
        },
      );

      expect(parsed.distanceIndex, 3);
      expect(parsed.playerFor('uid-atle')?.distanceIndex, 3);
      expect(parsed.playerFor('uid-sam')?.distanceIndex, 5);
    });

    test('uses each handicap jyly maximum instead of the final rung', () {
      final parsed = CompeteMatchResultData.fromMatchMap(
        raw: <dynamic, dynamic>{
          'type': 'jyly',
          'gameMode': 'handicap',
          'finished': true,
          'distanceIndex': 8,
          'player1DistanceIndex': 8,
          'player2DistanceIndex': 11,
          'player1': {
            'uid': 'uid-atle',
            'displayName': 'Atle',
            'score': 571,
            'distanceIndex': 5,
            'maxDistanceIndex': 8,
          },
          'player2': {
            'uid': 'uid-sam',
            'displayName': 'Sam',
            'score': 406,
            'distanceIndex': 6,
            'maxDistanceIndex': 11,
          },
        },
      );

      expect(parsed.player1.distanceIndex, 8);
      expect(parsed.player2.distanceIndex, 11);
      expect(
        parsed.ladderSteps(playerMaxIndex: parsed.player1.distanceIndex),
        const [3, 8],
      );
      expect(
        parsed.ladderSteps(playerMaxIndex: parsed.player2.distanceIndex),
        const [6, 11],
      );
    });

    test('states the rating you now hold, with the swing in brackets', () {
      final gained = buildCompeteMatchShareData(
        result: result(
          player1Rating: const CompeteMatchPlayerRatingChange(
            oldRating: 1000,
            newRating: 1012,
            delta: 12,
          ),
        ),
        viewerUid: 'uid-atle',
      );
      expect(gained.stat?.label, 'NEW RATING');
      expect(gained.stat?.value, '1012');
      expect(gained.stat?.valueSuffix, '(+12)');

      final lost = buildCompeteMatchShareData(
        result: result(
          player1Score: 7,
          player2Score: 11,
          player1Rating: const CompeteMatchPlayerRatingChange(
            oldRating: 1000,
            newRating: 988,
            delta: -12,
          ),
        ),
        viewerUid: 'uid-atle',
      );
      expect(lost.stat?.value, '988');
      expect(lost.stat?.valueSuffix, '(-12)');
    });

    test('puts the distance in the second slot, as the games do', () {
      final data = buildCompeteMatchShareData(
        result: result(),
        viewerUid: 'uid-atle',
        distanceLabel: '7m',
      );
      expect(data.secondaryStat?.label, 'RANGE');
      expect(data.secondaryStat?.value, '7m');
    });

    test('drops the range when the caller has no distance to give', () {
      final data = buildCompeteMatchShareData(
        result: result(gameLabel: 'JYLY'),
        viewerUid: 'uid-atle',
      );
      expect(data.secondaryStat, isNull);
    });

    test('shrinks the hero as the score string grows', () {
      double sizeFor(int a, int b) {
        final data = buildCompeteMatchShareData(
          result: result(player1Score: a, player2Score: b),
          viewerUid: 'uid-atle',
        );
        return ShareCard.scoreFontSize(data.score, data.scoreLayout);
      }

      // Cornhole "11-7" through jyly "571-406": strictly smaller each step.
      final List<double> sizes = [
        sizeFor(9, 7),
        sizeFor(11, 7),
        sizeFor(11, 70),
        sizeFor(110, 70),
        sizeFor(571, 406),
      ];
      for (var i = 1; i < sizes.length; i++) {
        expect(sizes[i], lessThan(sizes[i - 1]), reason: 'step $i');
      }
    });

    test('a jyly scoreline fits the card', () {
      final data = buildCompeteMatchShareData(
        result: result(gameLabel: 'JYLY', player1Score: 571, player2Score: 406),
        viewerUid: 'uid-atle',
      );
      expect(data.score, '571-406');
      // 7 glyphs at ~0.55em each has to stay inside the 1016px the card
      // gives its centre column.
      final size = ShareCard.scoreFontSize(data.score, data.scoreLayout);
      expect(data.score.length * size * 0.55, lessThan(1016));
    });

    test('titles an unnamed mode plainly', () {
      final data = buildCompeteMatchShareData(
        result: result(gameLabel: 'Match'),
        viewerUid: 'uid-atle',
      );
      expect(data.title, 'Match');
    });
  });
}
