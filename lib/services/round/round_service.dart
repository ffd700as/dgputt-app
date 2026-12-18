import 'package:firebase_database/firebase_database.dart';
import 'package:dgputt/models/round/round.dart';
import 'package:dgputt/models/round/basket_point.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cloud_functions/cloud_functions.dart';

class RoundService {
  final DatabaseReference _db = FirebaseDatabase.instance.ref();
  final FirebaseFunctions _functions = FirebaseFunctions.instance;

  /// Generate a new push key for a round for the given user.
  String generateRoundId(String uid) {
    final key = _db.child('_rounds/$uid').push().key;
    if (key == null) {
      throw Exception('Failed to generate roundId');
    }
    return key;
  }

  Future<String> createRound(Round round) async {
    final uid = round.uid;
    final newKey = _db.child('_rounds/$uid').push().key;
    final roundId = newKey ?? round.id;
    if (roundId.isEmpty) {
      throw Exception('createRound failed: empty roundId');
    }
    final roundMap = _roundToJson(round.copyWith(id: roundId));
    await _db.child('_rounds/$uid/$roundId').set(roundMap);
    return roundId;
  }

  Future<void> startRoundCF(
    String uid,
    String layoutId,
    int startHole,
    String roundId, {
    RoundType? type,
    String? customTypeId,
    Offset? aimPoint,
  }) async {
    final callable = _functions.httpsCallable('startRoundWithLayoutSnapshot');
    try {
      final params = {
        'uid': uid,
        'layoutId': layoutId,
        'startHole': startHole,
        'roundId': roundId,
      };
      if (type != null) params['type'] = type.index;
      if (customTypeId != null) params['customTypeId'] = customTypeId;
      if (aimPoint != null) {
        params['aimPointX'] = aimPoint.dx;
        params['aimPointY'] = aimPoint.dy;
      }
      await callable.call(params);
    } on FirebaseFunctionsException {
      rethrow;
    } catch (e) {
      throw Exception('startRound failed: $e');
    }
  }

  Future<void> updateRound(Round round) async {
    final uid = round.uid;
    final roundId = round.id;
    if (roundId.isEmpty) {
      debugPrint('updateRound called with empty roundId; skipping write');
      return;
    }
    final roundMap = _roundToJson(round);
    await _db.child('_rounds/$uid/$roundId').set(roundMap);
  }

  Future<Round?> getRoundById(String uid, String roundId) async {
    final snapshot = await _db.child('_rounds/$uid/$roundId').get();
    if (!snapshot.exists) return null;
    final raw = snapshot.value;
    if (raw is! Map) return null;
    final data = Map<String, dynamic>.from(raw);
    return _roundFromJson(data);
  }

  Future<void> deleteRound(String uid, String roundId) async {
    if (roundId.isEmpty) {
      debugPrint('deleteRound called with empty roundId; skipping');
      return;
    }
    await _db.child('_rounds/$uid/$roundId').remove();
  }

  Future<List<Round>> getUserRounds(String uid) async {
    final snapshot = await _db.child('_rounds/$uid').get();
    if (!snapshot.exists) return [];
    final raw = snapshot.value;
    if (raw is! Map) return [];
    final data = Map<String, dynamic>.from(raw);
    final rounds = <Round>[];
    data.forEach((key, value) {
      if (value is! Map) return;
      final roundData = Map<String, dynamic>.from(value);
      final r = _roundFromJson(roundData);
      if (r != null) rounds.add(r);
    });
    return rounds;
  }

  Map<String, dynamic> _roundToJson(Round round) {
    return {
      'id': round.id,
      'uid': round.uid,
      'courseId': round.courseId,
      'layoutId': round.layoutId,
      'courseNameSnapshot': round.courseNameSnapshot,
      'layoutNameSnapshot': round.layoutNameSnapshot,
      'holeParsSnapshot': round.holeParsSnapshot.map(
        (k, v) => MapEntry(k.toString(), v),
      ),
      'totalParSnapshot': round.totalParSnapshot,
      'holeCountSnapshot': round.holeCountSnapshot,
      'aimPointX': round.aimPointSnapshot?.dx,
      'aimPointY': round.aimPointSnapshot?.dy,
      'type': round.type?.index,
      'customTypeId': round.customTypeId,
      'startTime': round.startTime.millisecondsSinceEpoch,
      'endTime': round.endTime?.millisecondsSinceEpoch,
      'totalPutts': round.totalPutts,
      'totalHits': round.totalHits,
      'totalScore': round.totalScore,
      'isFinished': round.isFinished,
      'putts': _mapOfPuttListToJson(round.putts),
      'scores': _scoresMapToJson(round.scores),
    };
  }

  Round? _roundFromJson(Map<String, dynamic> json) {
    try {
      final startMs = (json['startTime'] as num?)?.toInt();
      if (startMs == null) throw Exception('missing startTime');

      return Round(
        id: (json['id'] as String?) ?? '',
        uid: (json['uid'] as String?) ?? '',
        courseId: (json['courseId'] as String?) ?? '',
        layoutId: (json['layoutId'] as String?) ?? '',
        courseNameSnapshot: json['courseNameSnapshot'] as String?,
        layoutNameSnapshot: json['layoutNameSnapshot'] as String?,
        holeParsSnapshot: _holeParsFromJson(json['holeParsSnapshot']),
        totalParSnapshot: (json['totalParSnapshot'] as int?) ?? 0,
        holeCountSnapshot: (json['holeCountSnapshot'] as int?) ?? 0,
        aimPointSnapshot:
            (json['aimPointX'] != null && json['aimPointY'] != null)
            ? Offset(
                (json['aimPointX'] as num).toDouble(),
                (json['aimPointY'] as num).toDouble(),
              )
            : null,
        type: (json['type'] != null)
            ? RoundType.values[json['type'] as int]
            : null,
        customTypeId: json['customTypeId'] as String?,
        startTime: DateTime.fromMillisecondsSinceEpoch(startMs),
        endTime: (json['endTime'] != null)
            ? DateTime.fromMillisecondsSinceEpoch(json['endTime'])
            : null,
        totalPutts: (json['totalPutts'] as int?) ?? 0,
        totalHits: (json['totalHits'] as int?) ?? 0,
        totalScore: json['totalScore'] as int?,
        isFinished: json['isFinished'] as bool? ?? false,
        putts: _mapOfPuttListFromJson(json['putts']),
        scores: _scoresMapFromJson(json['scores']),
      );
    } catch (e) {
      debugPrint('Error parsing round: $e');
      return null;
    }
  }

  Map<String, dynamic>? _mapOfPuttListToJson(Map<int, List<RoundPutt>>? putts) {
    if (putts == null) return null;
    final result = <String, dynamic>{};
    putts.forEach((holeNumber, list) {
      result[holeNumber.toString()] = list
          .map((p) => _roundPuttToJson(p))
          .toList();
    });
    return result;
  }

  /// Support legacy data where hole pars might be stored as a list or omitted
  Map<int, int> _holeParsFromJson(dynamic json) {
    final map = <int, int>{};
    if (json == null) return map;
    if (json is Map) {
      json.forEach((k, v) {
        final key = int.tryParse(k.toString());
        final val = (v as num?)?.toInt();
        if (key != null && val != null) map[key] = val;
      });
    } else if (json is List) {
      for (var i = 0; i < json.length; i++) {
        if (i == 0) continue;
        final val = json[i];
        if (val == null) continue;
        map[i] = (val as num).toInt();
      }
    }
    return map;
  }

  Map<int, List<RoundPutt>>? _mapOfPuttListFromJson(dynamic puttsJson) {
    if (puttsJson == null) return null;
    final puttsMap = <int, List<RoundPutt>>{};

    // Case A: root is a Map<String, dynamic>
    if (puttsJson is Map) {
      puttsJson.forEach((holeKey, holeValue) {
        final holeNumber = int.tryParse(holeKey) ?? -1;
        if (holeNumber < 1) return;
        puttsMap[holeNumber] = _parseHoleValue(holeValue);
      });

      // Case B: root is a List (Firebase may convert numeric-keyed maps to arrays)
    } else if (puttsJson is List) {
      for (var idx = 0; idx < puttsJson.length; idx++) {
        final holeNumber = idx;
        if (holeNumber < 1) continue; // skip index 0 if unused
        final holeValue = puttsJson[idx];
        if (holeValue == null) continue;
        puttsMap[holeNumber] = _parseHoleValue(holeValue);
      }
    } else {
      debugPrint('puttsJson was not a Map or List -- unexpected');
      return null;
    }

    return puttsMap;
  }

  Map<String, dynamic>? _scoresMapToJson(Map<int, PuttFor>? scores) {
    if (scores == null) return null;
    final result = <String, dynamic>{};
    scores.forEach((hole, pf) {
      result[hole.toString()] = pf.index;
    });
    return result;
  }

  Map<int, PuttFor>? _scoresMapFromJson(dynamic json) {
    if (json == null) return null;
    final map = <int, PuttFor>{};

    // Firebase can return a Map<String,int> or a List<int> when all keys are
    // numeric. Support both formats.
    if (json is Map) {
      json.forEach((k, v) {
        final hole = int.tryParse(k.toString());
        if (hole != null && v != null) {
          map[hole] = PuttFor.values[v as int];
        }
      });
    } else if (json is List) {
      for (var i = 0; i < json.length; i++) {
        final v = json[i];
        if (v == null) continue;
        if (i == 0) continue; // index 0 is unused when stored as list
        map[i] = PuttFor.values[v as int];
      }
    }
    return map;
  }

  /// Helper to turn the raw hole-entry (List or Map) into `List<RoundPutt>`
  List<RoundPutt> _parseHoleValue(dynamic holeValue) {
    final list = <RoundPutt>[];

    // If stored as a JSON array:
    if (holeValue is List) {
      for (var item in holeValue) {
        list.add(_roundPuttFromJson(Map<String, dynamic>.from(item)));
      }

      // If Firebase encoded it as a Map of index-keys:
    } else if (holeValue is Map) {
      holeValue.forEach((_, item) {
        list.add(_roundPuttFromJson(Map<String, dynamic>.from(item as Map)));
      });
    }
    return list;
  }

  Map<String, dynamic> _roundPuttToJson(RoundPutt putt) => {
    'dstIndex': putt.dstIndex,
    'courseHole': putt.courseHole,
    'hit': putt.hit,
    'stance': putt.stance?.index,
    'putter': putt.putter,
    'style': putt.style?.index,
    'wind': putt.wind?.index,
    'elevation': putt.elevation?.index,
    'tension': putt.tension?.index,
    'obstacle': putt.obstacle?.index,
    'footing': putt.footing?.index,
    'hitPointX': putt.hitPoint?.x.index,
    'hitPointY': putt.hitPoint?.y.index,
    'missPointX': putt.missPoint?.x.index,
    'missPointY': putt.missPoint?.y.index,
    'hitX': putt.hitX,
    'hitY': putt.hitY,
    'missX': putt.missX,
    'missY': putt.missY,
    'puttFor': putt.puttFor.index,
  };

  RoundPutt _roundPuttFromJson(Map<String, dynamic> json) => RoundPutt(
    dstIndex: json['dstIndex'] as int,
    courseHole: json['courseHole'] as int,
    hit: json['hit'] as bool,
    stance: (json['stance'] != null)
        ? Stance.values[json['stance'] as int]
        : null,
    putter: json['putter'] as String?,
    style: (json['style'] != null) ? Style.values[json['style'] as int] : null,
    wind: (json['wind'] != null)
        ? WindDirection.values[json['wind'] as int]
        : null,
    elevation: (json['elevation'] != null)
        ? Elevation.values[json['elevation'] as int]
        : null,
    tension: (json['tension'] != null)
        ? TensionLevel.values[json['tension'] as int]
        : null,
    obstacle: (json['obstacle'] != null)
        ? Obstacle.values[json['obstacle'] as int]
        : null,
    footing: (json['footing'] != null)
        ? Footing.values[json['footing'] as int]
        : null,
    hitPoint: (json['hitPointX'] != null && json['hitPointY'] != null)
        ? BasketPoint(
            BasketX.values[json['hitPointX'] as int],
            BasketY.values[json['hitPointY'] as int],
          )
        : null,
    missPoint: (json['missPointX'] != null && json['missPointY'] != null)
        ? BasketPoint(
            BasketX.values[json['missPointX'] as int],
            BasketY.values[json['missPointY'] as int],
          )
        : null,
    hitX: (json['hitX'] as num?)?.toDouble(),
    hitY: (json['hitY'] as num?)?.toDouble(),
    missX: (json['missX'] as num?)?.toDouble(),
    missY: (json['missY'] as num?)?.toDouble(),
    puttFor: (json['puttFor'] != null)
        ? PuttFor.values[json['puttFor'] as int]
        : PuttFor.par,
  );
}
