import 'package:dgputt/models/cornhole_models.dart';

/// A cornhole round's matches as they stand on the baskets: what is being
/// played, what starts next, what waits, and what is done.
class CornholeMatchQueue {
  const CornholeMatchQueue({
    required this.inProgress,
    required this.ready,
    required this.waiting,
    required this.finished,
    required this.walkovers,
    required this.baskets,
  });

  /// Started and not finished, by number. These hold the baskets.
  final List<CornholeMatch> inProgress;

  /// Not started, by number, with a basket free to start on. Every match not
  /// started where the event set no basket count.
  final List<CornholeMatch> ready;

  /// Not started, by number, waiting for a basket to free up.
  final List<CornholeMatch> waiting;

  /// Played to the end, by number.
  final List<CornholeMatch> finished;

  /// Byes, which need no basket.
  final List<CornholeMatch> walkovers;

  /// The event's basket count, or null where none was set.
  final int? baskets;

  /// The matches on the baskets: those being played, then those about to be.
  List<CornholeMatch> get onBaskets => <CornholeMatch>[...inProgress, ...ready];

  bool isReady(CornholeMatch match) => ready.contains(match);

  bool isWaiting(CornholeMatch match) => waiting.contains(match);
}

/// How [me] stands in a round: which match, against whom, and how it went.
class CornholeMyMatch {
  const CornholeMyMatch({
    required this.match,
    required this.opponentName,
    required this.myScore,
    required this.opponentScore,
    required this.isBye,
    required this.won,
  });

  final CornholeMatch match;
  final String opponentName;
  final int myScore;
  final int opponentScore;
  final bool isBye;

  /// True or false once decided; null for a draw or an unfinished match.
  final bool? won;
}

/// Orders a cornhole round's matches and describes the viewer's own.
class CornholeMatchQueueService {
  const CornholeMatchQueueService._();

  static const String byeUid = 'BYE';

  /// Splits [matches] by where they stand. A basket is held by every match
  /// in progress, so the matches not started take the baskets left free, in
  /// number order, and the rest wait. With no [baskets] none wait.
  static CornholeMatchQueue build(
    Iterable<CornholeMatch> matches, {
    int? baskets,
  }) {
    final List<CornholeMatch> ordered = matches.toList()
      ..sort(CornholeMatch.compareByNumberThenId);
    final List<CornholeMatch> inProgress = <CornholeMatch>[];
    final List<CornholeMatch> notStarted = <CornholeMatch>[];
    final List<CornholeMatch> finished = <CornholeMatch>[];
    final List<CornholeMatch> walkovers = <CornholeMatch>[];
    for (final CornholeMatch m in ordered) {
      if (m.isWalkover) {
        walkovers.add(m);
      } else if (m.finished ?? false) {
        finished.add(m);
      } else if (m.started ?? false) {
        inProgress.add(m);
      } else {
        notStarted.add(m);
      }
    }
    final int? limit = (baskets != null && baskets > 0) ? baskets : null;
    final int free = limit == null
        ? notStarted.length
        : (limit - inProgress.length).clamp(0, notStarted.length);
    return CornholeMatchQueue(
      inProgress: inProgress,
      ready: notStarted.sublist(0, free),
      waiting: notStarted.sublist(free),
      finished: finished,
      walkovers: walkovers,
      baskets: limit,
    );
  }

  /// The match [uid] plays in [matches], from their side of it, or null
  /// where they are in none. A doubles player is found through their team's
  /// members.
  static CornholeMyMatch? findMine(
    Iterable<CornholeMatch> matches,
    String uid,
  ) {
    if (uid.isEmpty) return null;

    bool hasPlayer(Map<String, dynamic> side) {
      if (side['uid']?.toString() == uid) return true;
      final Object? raw = side['members'];
      if (raw is! List) return false;
      return raw.any((m) => m is Map && m['uid']?.toString() == uid);
    }

    int scoreOf(Map<String, dynamic> side) =>
        int.tryParse('${side['score'] ?? 0}') ?? 0;

    for (final CornholeMatch match in matches) {
      final Map<String, dynamic> me;
      final Map<String, dynamic> them;
      if (hasPlayer(match.player1)) {
        me = match.player1;
        them = match.player2;
      } else if (hasPlayer(match.player2)) {
        me = match.player2;
        them = match.player1;
      } else {
        continue;
      }
      final bool isBye = them['uid']?.toString() == byeUid;
      final int myScore = scoreOf(me);
      final int opponentScore = scoreOf(them);
      bool? won;
      if (isBye) {
        won = true;
      } else if ((match.finished ?? false) && !match.isDraw) {
        if (me['winner'] == true) {
          won = true;
        } else if (them['winner'] == true) {
          won = false;
        } else if (myScore != opponentScore) {
          won = myScore > opponentScore;
        }
      }
      return CornholeMyMatch(
        match: match,
        opponentName: (them['displayName']?.toString() ?? '').trim().isEmpty
            ? 'your opponent'
            : them['displayName'].toString().trim(),
        myScore: myScore,
        opponentScore: opponentScore,
        isBye: isBye,
        won: won,
      );
    }
    return null;
  }

  /// "Match 3" by short id or number, as the match cards name it.
  static String matchLabel(CornholeMatch match) {
    final String shortId = match.shortId?.trim() ?? '';
    if (shortId.isNotEmpty) return 'Match $shortId';
    final int? number = match.number;
    return number != null ? 'Match $number' : 'Your match';
  }

  /// Whether the viewer's match belongs on top as a card rather than as a
  /// line: once it is finished, so the result is the first thing they see.
  static bool liftToTop(CornholeMyMatch mine, CornholeMatchQueue queue) {
    return !mine.isBye && (mine.match.finished ?? false);
  }

  /// A short line naming the viewer's match and opponent and where it
  /// stands, for while the match is still to be played or in progress.
  static String describe(CornholeMyMatch mine, CornholeMatchQueue queue) {
    final CornholeMatch match = mine.match;
    if (mine.isBye) return 'Bye this round';

    final String head = '${matchLabel(match)} vs ${mine.opponentName}';
    if (match.finished ?? false) {
      final String score = '${mine.myScore}-${mine.opponentScore}';
      if (match.isDraw) return '$head, draw $score';
      return switch (mine.won) {
        true => '$head, won $score',
        false => '$head, lost $score',
        null => '$head, played',
      };
    }
    if (match.started ?? false) return '$head, playing';
    if (queue.isWaiting(match)) return '$head, waiting';
    if (queue.baskets != null && queue.isReady(match)) {
      return '$head, basket free';
    }
    return head;
  }
}
