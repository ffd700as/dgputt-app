import 'package:dgputt/components/games/game_data_cards.dart';
import 'package:dgputt/components/games/progress_bar.dart';
import 'package:dgputt/design_system/app_view_extensions.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/services/data/db_service.dart';
import 'package:material_ui/material_ui.dart';

class GameData extends StatefulWidget {
  final String game;
  final bool jyly,
      stormputt,
      runsjo,
      survival,
      shortMode,
      hits,
      goingUp,
      finished,
      madslien;
  final double percent;
  final int score,
      gameInit,
      puttsPerSequence,
      totalPutts,
      putts,
      roundDst,
      amountOfPutters,
      targetDistance;

  const GameData({
    super.key,
    this.jyly = false,
    this.stormputt = false,
    this.runsjo = false,
    this.survival = false,
    this.madslien = false,
    this.shortMode = false,
    this.goingUp = false,
    this.roundDst = 0,
    this.hits = false,
    this.finished = false,
    this.amountOfPutters = 0,
    this.targetDistance = 0,
    required this.percent,
    required this.score,
    required this.game,
    required this.gameInit,
    required this.puttsPerSequence,
    required this.totalPutts,
    required this.putts,
  });

  @override
  GameDataState createState() => GameDataState();
}

class GameDataState extends State<GameData> {
  late Future future;

  @override
  void initState() {
    super.initState();
    final dbService = DbService();
    future = dbService.fetchTotalGameData(widget.game);
  }

  @override
  Widget build(BuildContext context) {
    final view = View.of(context);
    final screenWidth = view.logicalWidth;
    return FutureBuilder(
      future: future,
      builder: (BuildContext context, AsyncSnapshot snapshot) {
        if (snapshot.connectionState == ConnectionState.done) {
          var data = snapshot.data!.snapshot.value;
          if (data != null) {
            int gameHits = data['hits'],
                gamePutts = data['putts'],
                gameScore = data['score'],
                gamePb = data['pb'] ?? 0,
                gameRounds = data['rounds'],
                runsjoProgressScore = 0,
                runsjoProgressPutts = 0;

            final bool isJylyLong = widget.game == 'jylylong';
            final double jylyMaxPerPutt = isJylyLong ? 15 : 10;
            final double jylyMaxRoundScore = jylyMaxPerPutt * 100;

            double gameAvgHitsPercent = (gameHits / gamePutts) * 100,
                gameAvgHits = gameHits / gameRounds,
                gameAvgPutts = gamePutts / gameRounds,
                gameAvgScore = gameScore / gameRounds,
                jylyAvgScorePercent =
                    (gameScore / (gamePutts * jylyMaxPerPutt)) * 100,
                jylyPbPercent = jylyMaxRoundScore == 0
                    ? 0
                    : (gamePb / jylyMaxRoundScore) * 100,
                runsjoPbPercent = widget.shortMode
                    ? ((10 + (gamePb - 10) / 2) / gamePb) * 100
                    : ((22 + (gamePb - 22) / 2) / gamePb) * 100,
                madslienPbPercent = 100,
                runsjoAvgMarkerLineWidth = 0.0,
                runsjoPbMarkerLineWidth = 0.0,
                gamePbPercent = (gamePb / widget.totalPutts) * 100,
                hitsGamePbPercent = (100 / gamePb) * 100,
                a1 = 0.01046,
                a2 = 0.000162,
                b1 = 0.000833,
                b2 = 0.0000231,
                atlesGhostCalc =
                    widget.gameInit *
                        (a1 * gameAvgHits -
                            a2 * (gameAvgHits * gameAvgHits) -
                            (b1 * gameAvgHits -
                                b2 * (gameAvgHits * gameAvgHits))) -
                    (widget.gameInit * widget.gameInit) *
                        (b1 * gameAvgHits - b2 * (gameAvgHits * gameAvgHits));

            if (!widget.shortMode) {
              if (widget.goingUp) {
                runsjoProgressScore = widget.roundDst;
              } else {
                if (widget.finished && widget.putts <= 100) {
                  runsjoProgressScore = 12;
                } else {
                  runsjoProgressScore = 11 - widget.roundDst;
                }
              }
            } else {
              if (widget.goingUp) {
                runsjoProgressScore = widget.roundDst;
              } else {
                if (widget.finished && widget.putts <= 100) {
                  runsjoProgressScore = 6;
                } else {
                  runsjoProgressScore = 5 - widget.roundDst;
                }
              }
            }

            if (!widget.shortMode) {
              runsjoProgressPutts = 12;
            } else {
              runsjoProgressPutts = 6;
            }

            if (widget.shortMode && widget.goingUp) {
              runsjoAvgMarkerLineWidth =
                  screenWidth * (widget.putts / ((gamePutts / gameRounds + 2)));
              runsjoPbMarkerLineWidth =
                  screenWidth * (widget.putts / ((gamePb) + 2));
            } else if (widget.shortMode && !widget.goingUp) {
              runsjoAvgMarkerLineWidth =
                  screenWidth *
                  ((widget.putts + 2) / ((gamePutts / gameRounds + 2)));
              runsjoPbMarkerLineWidth =
                  screenWidth * ((widget.putts + 2) / ((gamePb) + 2));
            } else if (!widget.shortMode && widget.goingUp) {
              runsjoAvgMarkerLineWidth =
                  screenWidth * (widget.putts / ((gamePutts / gameRounds) + 2));
              runsjoPbMarkerLineWidth =
                  screenWidth * (widget.putts / ((gamePb) + 2));
            } else if (!widget.shortMode && !widget.goingUp) {
              runsjoAvgMarkerLineWidth =
                  screenWidth *
                  ((widget.putts + 2) / ((gamePutts / gameRounds) + 2));
              runsjoPbMarkerLineWidth =
                  screenWidth * ((widget.putts + 2) / ((gamePb) + 2));
            } else {
              runsjoAvgMarkerLineWidth = 0;
              runsjoPbMarkerLineWidth = 0;
            }

            return Column(
              children: [
                GameDataCards(
                  jyly: widget.jyly,
                  avg: widget.jyly
                      ? gameAvgScore
                      : widget.hits
                      ? gameAvgPutts
                      : gameAvgHits,
                  pb: gamePb,
                  percent: widget.percent,
                  score: widget.score,
                  hits: widget.hits,
                  avgPercent: widget.jyly
                      ? jylyAvgScorePercent
                      : gameAvgHitsPercent,
                  pbPercent: gamePb == 0
                      ? 0
                      : widget.jyly
                      ? jylyPbPercent
                      : widget.runsjo
                      ? runsjoPbPercent
                      : widget.madslien
                      ? madslienPbPercent
                      : widget.hits
                      ? hitsGamePbPercent
                      : gamePbPercent,
                ),
                const VerticalGap.small(),
                if (!widget.survival)
                  ProgressBar(
                    halfWay: widget.runsjo ? true : false,
                    // jyly
                    avgMarkerlineWidth: widget.jyly
                        ? screenWidth *
                              (gameScore / gameRounds / jylyMaxRoundScore)
                        // hundred
                        : widget.hits
                        ? screenWidth *
                              (widget.putts / (gamePutts / gameRounds))
                        // runsjo
                        : widget.runsjo
                        ? runsjoAvgMarkerLineWidth
                        // others
                        : screenWidth * (gameHits / gamePutts),
                    ghostMarkerlineWidth: widget.stormputt
                        ? screenWidth * atlesGhostCalc
                        : widget.jyly
                        ? screenWidth *
                              ((widget.gameInit * (gameScore / gameRounds)) *
                                  5 /
                                  100) /
                              jylyMaxRoundScore
                        : widget.hits || widget.runsjo
                        ? 0
                        : screenWidth *
                              (widget.gameInit *
                                  (gameHits /
                                      gamePutts *
                                      widget.puttsPerSequence)) /
                              widget.totalPutts,
                    pbMarkerlineWidth: gamePb == 0
                        ? 0
                        : widget.jyly
                        ? screenWidth * (gamePb / jylyMaxRoundScore)
                        : widget.hits
                        ? screenWidth * (widget.putts / gamePb)
                        : widget.runsjo
                        ? runsjoPbMarkerLineWidth
                        : screenWidth * (gamePb / widget.totalPutts),
                    percent: widget.percent,
                    score: widget.runsjo ? runsjoProgressScore : widget.score,
                    putts: widget.runsjo
                        ? runsjoProgressPutts
                        : widget.totalPutts,
                  ),
              ],
            );
          }
        }
        return Column(
          children: [
            GameDataCards(
              jyly: widget.jyly,
              avg: 0,
              pb: 0,
              percent: widget.percent,
              score: widget.score,
              hits: widget.hits,
              avgPercent: 0,
              pbPercent: 0,
            ),
            const VerticalGap.small(),
            if (!widget.survival)
              ProgressBar(
                halfWay: widget.runsjo ? true : false,
                avgMarkerlineWidth: 3,
                ghostMarkerlineWidth: 3,
                pbMarkerlineWidth: 3,
                percent: widget.percent,
                score: widget.score,
                putts: widget.totalPutts,
              ),
          ],
        );
      },
    );
  }
}
