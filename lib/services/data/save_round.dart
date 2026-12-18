import 'package:dgputt/models/round.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:material_ui/material_ui.dart';

class ScoreService {
  final db = FirebaseDatabase.instance;

  Map<String, dynamic> buildRoundData(Round round, DateTime date) {
    return {
      'game': round.game!.toLowerCase() + round.dst!,
      'score': round.score,
      'opponentScore': round.opponentScore,
      'putts': round.putts,
      'hits': round.hits,
      'hitsPerDst': round.hitsPerDst,
      'puttsPerDst': round.puttsPerDst,
      'hitsPerSequence': round.hitsPerSequence,
      'puttsPerSequence': round.puttsPerSequence,
      'tags': round.tags,
      'rated': round.rated,
      'win': round.win,
      'finishedEarly': round.finishedEarly,
      if (round.fromWatch == true) 'fromWatch': true,
      'dateTime': date.toIso8601String(),
      'dateTimeUtc': date.toUtc().toIso8601String(),
    };
  }

  Future saveRound(
    Round round,
    BuildContext? context, {
    Map<String, Object?>? extraFields,
  }) async {
    try {
      DateTime date = DateTime.now();
      Map<String, dynamic> data = buildRoundData(round, date);
      if (extraFields != null) data.addAll(extraFields);

      // Save round
      DatabaseReference newRoundRef = db.ref('_dgputt2/${round.uid}').push();
      await newRoundRef.set(data);

      // Count round
      DatabaseReference countRoundRef = db.ref('_dgputt2/_rounds').push();
      await countRoundRef.set({...data, 'user': round.uid});

      if (round.game == 'jyly' && round.rated!) {
        DatabaseReference newJylyRoundRef = db
            .ref('_totalStats/user/${round.uid}/advancedGameStats/jyly/rounds')
            .push();
        await newJylyRoundRef.set({
          'score': round.score,
          'hits': round.hits,
          'hitsPerDst': round.hitsPerDst,
          'puttsPerDst': round.puttsPerDst,
          'hitsPerSequence': round.hitsPerSequence,
          'puttsPerSequence': round.puttsPerSequence,
          'dateTime': date.toIso8601String(),
          'dateTimeUtc': date.toUtc().toIso8601String(),
        });
      }
    } catch (e) {
      await FirebaseCrashlytics.instance.recordError(
        e,
        StackTrace.current,
        reason: '$e',
      );
      throw Exception(e);
    }
  }
}
