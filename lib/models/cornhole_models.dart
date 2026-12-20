import 'package:dgputt/utils/map_utils.dart';

/// Rating movement one player took from a single match, as stored under the
/// match's `ratingSummary` node.
class CornholeMatchRatingChange {
  const CornholeMatchRatingChange({
    required this.oldRating,
    required this.newRating,
    required this.delta,
  });

  final int oldRating;
  final int newRating;
  final int delta;

  static CornholeMatchRatingChange? fromMap(dynamic raw) {
    if (raw is! Map) return null;
    final int? oldRating = (raw['old'] as num?)?.toInt();
    final int? newRating = (raw['new'] as num?)?.toInt();
    if (oldRating == null || newRating == null) return null;
    return CornholeMatchRatingChange(
      oldRating: oldRating,
      newRating: newRating,
      delta: (raw['delta'] as num?)?.toInt() ?? (newRating - oldRating),
    );
  }
}

class CornholeMatch {
  String? id;
  String? shortId;
  Map<String, dynamic> player1;
  Map<String, dynamic> player2;
  bool? finished;

  /// A player pressed Save & Finish. `finished` is set already when the
  /// deciding score is entered, which can still be undone.
  bool confirmed;

  /// The match is confirmed, but not yet in all players' statistics.
  final bool statsPending;
  bool? started;
  bool? editingScore;
  int? number;
  bool? suddenDeath;

  /// True when the match ended level in an event that allows draws. Written
  /// with the result, so a cancelled 0-0 with no winner never reads as one.
  bool draw;
  int? startingMemberOffset;
  String? starterUid;

  /// Per-slot rating movement written when the match was rated, keyed
  /// `player1` / `player2`. Null until the match has been rated.
  Map<String, dynamic>? ratingSummary;

  CornholeMatch({
    this.id,
    this.shortId,
    required this.player1,
    required this.player2,
    this.finished,
    this.confirmed = false,
    this.statsPending = false,
    this.started,
    this.editingScore,
    this.number,
    this.suddenDeath,
    this.draw = false,
    this.startingMemberOffset,
    this.starterUid,
    this.ratingSummary,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'shortId': shortId,
    'player1': player1,
    'player2': player2,
    'finished': finished,
    if (confirmed) 'confirmed': true,
    'started': started,
    'editingScore': editingScore,
    'number': number,
    'suddenDeath': suddenDeath,
    'draw': draw,
    'startingMemberOffset': startingMemberOffset,
    'starterUid': starterUid,
    if (ratingSummary != null) 'ratingSummary': ratingSummary,
  };

  factory CornholeMatch.fromJson(Map<dynamic, dynamic>? json) {
    if (json == null) {
      throw ArgumentError('json cannot be null');
    }
    Map<String, dynamic> processedJson = convertKeysToStrings(json);

    Map<String, dynamic> player1Map = {};
    if (processedJson['player1'] is Map) {
      player1Map = convertKeysToStrings(
        Map<dynamic, dynamic>.from(processedJson['player1'] as Map),
      );
    }

    Map<String, dynamic> player2Map = {};
    if (processedJson['player2'] is Map) {
      player2Map = convertKeysToStrings(
        Map<dynamic, dynamic>.from(processedJson['player2'] as Map),
      );
    }

    int? parseNumber(dynamic value) {
      if (value == null) return null;
      if (value is int) return value;
      if (value is String) {
        return int.tryParse(value);
      }
      return null;
    }

    return CornholeMatch(
      id: processedJson['id'],
      shortId: processedJson['shortId']?.toString(),
      player1: player1Map,
      player2: player2Map,
      finished: processedJson['finished'] == true,
      confirmed:
          processedJson['finished'] == true &&
          processedJson['confirmed'] == true,
      statsPending: processedJson['statsPending'] == true,
      started: processedJson['started'],
      editingScore: processedJson['editingScore'] == true,
      number: parseNumber(processedJson['number']),
      suddenDeath: processedJson['suddenDeath'] == true,
      draw: processedJson['draw'] == true,
      startingMemberOffset: parseNumber(processedJson['startingMemberOffset']),
      starterUid: processedJson['starterUid']?.toString(),
      ratingSummary: processedJson['ratingSummary'] is Map
          ? convertKeysToStrings(
              Map<dynamic, dynamic>.from(processedJson['ratingSummary'] as Map),
            )
          : null,
    );
  }

  /// Finished and level in an event that allows draws.
  bool get isDraw => (finished ?? false) && draw && !isWalkover;

  bool get isWalkover {
    final String? p1Uid = player1['uid']?.toString();
    final String? p2Uid = player2['uid']?.toString();
    return p1Uid == 'BYE' || p2Uid == 'BYE';
  }

  /// Rating movement [uid] took from this match, or null when the match is
  /// unrated or [uid] did not play it.
  CornholeMatchRatingChange? ratingChangeFor(String uid) {
    final Map<String, dynamic>? summary = ratingSummary;
    if (summary == null || uid.isEmpty) return null;
    if (player1['uid']?.toString() == uid) {
      return CornholeMatchRatingChange.fromMap(summary['player1']);
    }
    if (player2['uid']?.toString() == uid) {
      return CornholeMatchRatingChange.fromMap(summary['player2']);
    }
    return null;
  }

  static int compareByNumberThenId(CornholeMatch a, CornholeMatch b) {
    final int? numA = a.number;
    final int? numB = b.number;
    if (numA != null || numB != null) {
      if (numA != null && numB != null) {
        final int numberCompare = numA.compareTo(numB);
        if (numberCompare != 0) return numberCompare;
      } else if (numA != null) {
        return -1;
      } else {
        return 1;
      }
    }

    final String aId = a.id ?? '';
    final String bId = b.id ?? '';
    final int idCompare = aId.compareTo(bId);
    if (idCompare != 0) return idCompare;

    final String aName =
        '${a.player1['displayName'] ?? ''}${a.player2['displayName'] ?? ''}';
    final String bName =
        '${b.player1['displayName'] ?? ''}${b.player2['displayName'] ?? ''}';
    return aName.compareTo(bName);
  }
}

class CornholeRound {
  int? roundNumber;
  List<CornholeMatch>? matches;

  CornholeRound({this.roundNumber, this.matches});

  factory CornholeRound.fromJson(Map<String, dynamic> json) => CornholeRound(
    roundNumber: json['roundNumber'],
    matches: json['matches'] != null
        ? List<CornholeMatch>.from(
            json['matches'].map((e) => CornholeMatch.fromJson(e)),
          )
        : null,
  );

  Map<String, dynamic> toJson() => {
    'roundNumber': roundNumber,
    'matches': matches?.map((e) => e.toJson()).toList(),
  };
}
