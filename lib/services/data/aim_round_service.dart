import 'package:dgputt/models/round.dart';
import 'package:dgputt/utils/aim_scoring.dart';
import 'package:firebase_database/firebase_database.dart';

class AimRoundSummary {
  const AimRoundSummary({
    this.pb,
    this.avgScore,
    this.avgPercent,
    this.avgAccuracy,
    this.avgPrecision,
  });

  final int? pb;
  final double? avgScore;
  final double? avgPercent;
  final double? avgAccuracy;
  final double? avgPrecision;
}

class AimRoundService {
  AimRoundService({FirebaseDatabase? database})
    : _db = database ?? FirebaseDatabase.instance;

  final FirebaseDatabase _db;

  Future<AimRoundSummary> fetchSummary({required String uid}) async {
    final statsData =
        (await _db.ref('_totalStats/user/$uid/statsPerGame/aim').once())
            .snapshot
            .value;

    double? avgScore;
    double? avgPercent;
    double? avgAccuracy;
    double? avgPrecision;
    int? pb;

    if (statsData is Map) {
      num n(String key) => (statsData[key] as num?) ?? 0;

      final rounds = n('rounds').toInt();
      final totalScore = n('score').toDouble();
      final totalHits = n('hits').toDouble();
      final totalPutts = n('putts').toDouble();
      final accCount = n('accuracyCount').toInt();
      final precCount = n('precisionCount').toInt();

      avgScore = rounds > 0 ? totalScore / rounds : null;
      avgPercent = totalPutts > 0 ? (totalHits / totalPutts) * 100 : null;
      avgAccuracy = accCount > 0
          ? n('totalAccuracy').toDouble() / accCount
          : null;
      avgPrecision = precCount > 0
          ? n('totalPrecision').toDouble() / precCount
          : null;
      pb = (statsData['pb'] as num?)?.toInt();
    }

    return AimRoundSummary(
      pb: pb,
      avgScore: avgScore,
      avgPercent: avgPercent,
      avgAccuracy: avgAccuracy,
      avgPrecision: avgPrecision,
    );
  }

  Future<void> saveAimRound({
    required Round round,
    required List<int> puttResults,
    required List<String> allDst,
    required List<String> dstList,
  }) async {
    final date = DateTime.now();
    final roundKey = _db.ref('_dgputt2/${round.uid}').push().key!;
    final countKey = _db.ref('_dgputt2/_rounds').push().key!;
    final roundData = _buildRoundData(round, date);
    final updates = <String, dynamic>{
      '_dgputt2/${round.uid}/$roundKey': roundData,
      '_dgputt2/_rounds/$countKey': {...roundData, 'user': round.uid},
    };

    _addAimPutts(updates, round, roundKey, date, puttResults, allDst, dstList);

    await _db.ref().update(updates);
  }

  Map<String, dynamic> _buildRoundData(Round round, DateTime date) {
    final isAim = round.game?.toLowerCase() == 'aim';
    final data = <String, dynamic>{
      'game': isAim ? 'aim' : round.game!.toLowerCase() + round.dst!,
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
      'dateTime': date.toIso8601String(),
      'dateTimeUtc': date.toUtc().toIso8601String(),
    };

    if (isAim) {
      data['aimVariant'] = round.dst;
      data['startTime'] = round.startTime?.toIso8601String();
      data['puttDurationsMs'] = round.puttDurationsMs;
      data['hitOffsetsX'] = round.hitOffsetsX;
      data['hitOffsetsY'] = round.hitOffsetsY;
      data['accuracy'] = round.accuracy;
      data['precision'] = round.precision;
    }

    return data;
  }

  void _addAimPutts(
    Map<String, dynamic> updates,
    Round round,
    String roundKey,
    DateTime date,
    List<int> puttResults,
    List<String> allDst,
    List<String> dstList,
  ) {
    final dateStr = date.toIso8601String().substring(0, 10);
    for (int i = 0; i < puttResults.length; i++) {
      final isHit = puttResults[i] == 1;
      final x = round.hitOffsetsX?[i];
      final y = round.hitOffsetsY?[i];
      final dstLabel = i < allDst.length ? allDst[i] : '';
      final dstIndex = dstList.indexOf(dstLabel);
      final effectiveDstIndex = dstIndex >= 0 ? dstIndex : 0;
      final pts = isHit
          ? aimHitScore(effectiveDstIndex)
          : -aimMissPenalty(effectiveDstIndex);
      final key = _db.ref('_aimPutts/${round.uid}').push().key!;
      final entry = <String, dynamic>{
        'roundId': roundKey,
        'hit': isHit,
        'dst': effectiveDstIndex,
        'pts': pts,
        'date': dateStr,
      };
      if (x != null && y != null) {
        entry['x'] = x;
        entry['y'] = y;
      }
      updates['_aimPutts/${round.uid}/$key'] = entry;
    }
  }
}
