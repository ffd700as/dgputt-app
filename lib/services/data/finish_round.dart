import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/models/round.dart';
import 'package:material_ui/material_ui.dart';

import 'save_round.dart';

/// Persists a finished game round.
///
/// Returns `true` when the round was saved successfully and `false` when the
/// save failed (the error is surfaced to the user here). Callers must gate any
/// "saved" confirmation and navigation on the returned value so a failed save
/// isn't reported as success.
Future<bool> finishRound({
  required Function changeLoadingState,
  int? score,
  int? opponentScore,
  String? game,
  String? dst,
  int? putts,
  int? hits,
  double? percentHits,
  List? hitsPerDst,
  List? puttsPerDst,
  List? hitsPerSequence,
  List? puttsPerSequence,
  List<String>? chosenTags,
  DateTime? startTime,
  List<int>? puttDurationsMs,
  List<double?>? hitOffsetsX,
  List<double?>? hitOffsetsY,
  bool? rated,
  bool? win,
  bool? finishedEarly,
  String? uid,
  String? eventPath,
  Map<String, Object?>? extraFields,
  required BuildContext context,
}) async {
  changeLoadingState();
  Round newRound = Round(
    date: DateTime.now(),
    score: score,
    opponentScore: opponentScore,
    game: game,
    dst: dst,
    putts: putts,
    hits: hits,
    misses: putts! - hits!,
    percentHits: percentHits,
    hitsPerDst: hitsPerDst,
    puttsPerDst: puttsPerDst,
    hitsPerSequence: hitsPerSequence,
    puttsPerSequence: puttsPerSequence,
    tags: chosenTags,
    startTime: startTime,
    puttDurationsMs: puttDurationsMs,
    hitOffsetsX: hitOffsetsX,
    hitOffsetsY: hitOffsetsY,
    rated: rated,
    win: win,
    finishedEarly: finishedEarly,
    uid: uid,
  );

  try {
    await ScoreService().saveRound(
      newRound,
      context,
      extraFields: {'eventPath': ?eventPath, ...?extraFields},
    );
    changeLoadingState();
    return true;
  } catch (e) {
    changeLoadingState();
    if (context.mounted) {
      showErrorSnackbar('An error occured', e.toString(), context);
    }
    return false;
  }
}
