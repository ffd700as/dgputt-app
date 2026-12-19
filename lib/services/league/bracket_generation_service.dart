import 'dart:math';

import 'package:dgputt/models/league_event_enums.dart';
import 'package:dgputt/services/league/bracket_seeding_service.dart';
import 'package:dgputt/utils/cornhole_starter.dart';
import 'package:dgputt/utils/map_utils.dart';
import 'package:dgputt/services/league/stations/bracket_stats_rounds.dart';

class BracketGenerationService {
  const BracketGenerationService({
    this._seedingService = const BracketSeedingService(),
  });

  final BracketSeedingService _seedingService;

  /// Builds the whole bracket, ready to write under the event.
  ///
  /// [drawMode] is the admin's choice at the moment they generate, not a
  /// setting on the event. [ratings] holds each player's current putting
  /// rating by uid and is only read for [BracketDrawMode.rating]; a team's
  /// rating is its members' average, so a doubles draw seeds on the same scale
  /// a singles one does.
  Map<String, Object?> buildGenerateBracketUpdates({
    required Map<String, dynamic> eventData,
    required PlayerMode playerMode,
    required String Function(Map<String, dynamic> playersMap, String? uid)
    displayNameForUid,
    required bool Function(String? pairId) isValidPairId,
    BracketDrawMode drawMode = BracketDrawMode.random,
    Map<String, int?> ratings = const <String, int?>{},
    Random? random,
  }) {
    final Map<String, dynamic> playersMap = (eventData['_players'] is Map)
        ? convertKeysToStrings(
            Map<dynamic, dynamic>.from(eventData['_players']),
          )
        : <String, dynamic>{};

    final bool doublesMode = playerMode == PlayerMode.doubles;
    final bool applySeeding = drawMode != BracketDrawMode.random;

    final List<String> unready = <String>[];
    final List<Map<String, dynamic>> participants = <Map<String, dynamic>>[];

    Map<String, String> pairNameMap = <String, String>{};
    final dynamic pairsRaw = eventData['_pairs'];
    if (pairsRaw is Map) {
      final Map<String, dynamic> pairs = convertKeysToStrings(
        Map<dynamic, dynamic>.from(pairsRaw),
      );
      pairs.forEach((pairId, raw) {
        if (raw is! Map) return;
        final Map<String, dynamic> pair = convertKeysToStrings(
          Map<dynamic, dynamic>.from(raw),
        );
        final String name = (pair['name'] ?? '').toString().trim();
        if (name.isNotEmpty) pairNameMap[pairId] = name;
      });
    }

    if (doublesMode) {
      final Map<String, List<Map<String, dynamic>>> teamMembers =
          <String, List<Map<String, dynamic>>>{};
      final List<String> unpaired = <String>[];
      playersMap.forEach((uid, raw) {
        if (raw is! Map) return;
        final Map<String, dynamic> p = convertKeysToStrings(
          Map<dynamic, dynamic>.from(raw),
        );
        if ((p['isDummy'] as bool?) == true) return;
        final bool checkedIn = (p['checkedIn'] as bool?) ?? false;
        final bool checkedOut = (p['checkedOut'] as bool?) ?? false;
        final String displayName = (p['displayName']?.toString() ?? uid).trim();
        if (!checkedIn || checkedOut) {
          unready.add(displayName.isEmpty ? uid : displayName);
          return;
        }
        final String pairId = (p['pairId'] ?? '').toString().trim();
        if (!isValidPairId(pairId)) {
          unpaired.add(displayName.isEmpty ? uid : displayName);
          return;
        }
        teamMembers.putIfAbsent(pairId, () => <Map<String, dynamic>>[]);
        teamMembers[pairId]!.add(<String, dynamic>{
          'uid': uid,
          'displayName': displayName.isEmpty ? uid : displayName,
          'seed': (p['seedingNumber'] as num?)?.toInt(),
          'rating': ratings[uid],
        });
      });

      if (unready.isNotEmpty) {
        throw StateError(
          'All players must be checked in: ${unready.join(', ')}',
        );
      }
      if (unpaired.isNotEmpty) {
        throw StateError(
          'All players must be assigned to teams: ${unpaired.join(', ')}',
        );
      }

      final List<String> incompleteTeams = <String>[];
      teamMembers.forEach((pairId, members) {
        if (members.length != 2) {
          final String label = pairNameMap[pairId] ?? pairId;
          incompleteTeams.add(label);
        }
      });
      if (incompleteTeams.isNotEmpty) {
        throw StateError(
          'All teams must have exactly 2 players: ${incompleteTeams.join(', ')}',
        );
      }

      teamMembers.forEach((pairId, members) {
        int seedSum = 0;
        int seedCount = 0;
        for (final m in members) {
          final int s = (m['seed'] as int?) ?? 0;
          if (s > 0) {
            seedSum += s;
            seedCount++;
          }
        }
        final int? teamSeed = seedCount > 0
            ? ((seedSum / seedCount).round())
            : null;
        // A team is as strong as its players on average, so a team of one
        // rated and one unrated player seeds on the rated one's number.
        int ratingSum = 0;
        int ratingCount = 0;
        for (final m in members) {
          final int? r = m['rating'] as int?;
          if (r != null) {
            ratingSum += r;
            ratingCount++;
          }
        }
        final int? teamRating = ratingCount > 0
            ? (ratingSum / ratingCount).round()
            : null;
        final String teamName = (pairNameMap[pairId] ?? '').trim().isNotEmpty
            ? pairNameMap[pairId]!.trim()
            : members
                  .map((m) => (m['displayName'] ?? '').toString())
                  .where((n) => n.trim().isNotEmpty)
                  .join(' / ');
        participants.add(<String, dynamic>{
          'uid': pairId,
          'seed': teamSeed,
          'rating': teamRating,
          'displayName': teamName.isEmpty ? pairId : teamName,
          'members': members
              .map(
                (m) => <String, dynamic>{
                  'uid': m['uid'],
                  'displayName': m['displayName'],
                  'sequences': <int>[],
                },
              )
              .toList(),
        });
      });
    } else {
      playersMap.forEach((uid, raw) {
        if (raw is! Map) return;
        final Map<String, dynamic> p = convertKeysToStrings(
          Map<dynamic, dynamic>.from(raw),
        );
        if ((p['isDummy'] as bool?) == true) return;
        final bool checkedIn = (p['checkedIn'] as bool?) ?? false;
        final bool checkedOut = (p['checkedOut'] as bool?) ?? false;
        if (!checkedIn || checkedOut) {
          unready.add((p['displayName']?.toString() ?? uid));
          return;
        }
        final int parsed = (p['seedingNumber'] as num?)?.toInt() ?? 0;
        final int? seed = parsed > 0 ? parsed : null;
        final String displayName = (p['displayName']?.toString() ?? uid).trim();
        participants.add(<String, dynamic>{
          'uid': uid,
          'seed': seed,
          'rating': ratings[uid],
          'displayName': displayName.isEmpty ? uid : displayName,
          'members': <Map<String, dynamic>>[
            <String, dynamic>{
              'uid': uid,
              'displayName': displayName.isEmpty ? uid : displayName,
              'sequences': <int>[],
            },
          ],
        });
      });
      if (unready.isNotEmpty) {
        throw StateError(
          'All players must be checked in: ${unready.join(', ')}',
        );
      }
    }

    if (participants.length < 2) {
      throw StateError(
        doublesMode
            ? 'At least 2 checked-in teams are required.'
            : 'At least 2 checked-in players are required.',
      );
    }

    final Random rng = random ?? Random();
    final Map<String, Map<String, dynamic>> participantByUid =
        <String, Map<String, dynamic>>{
          for (final p in participants) (p['uid'] ?? '').toString(): p,
        };

    final int size;
    final Map<String, int> rankByUid = <String, int>{};
    final Map<String, Object?> seedWrites = <String, Object?>{};
    final List<List<Map<String, dynamic>?>> firstRoundPairs =
        <List<Map<String, dynamic>?>>[];

    if (applySeeding) {
      final SeededBracket draw = _seedingService.seed(
        mode: drawMode,
        entrants: <BracketEntrant>[
          for (final p in participants)
            BracketEntrant(
              uid: (p['uid'] ?? '').toString(),
              seedingNumber: p['seed'] as int?,
              rating: p['rating'] as int?,
            ),
        ],
        rng: rng,
      );
      size = draw.size;
      rankByUid.addAll(draw.seedByUid);

      // The seed the draw actually used goes onto the roster, so a card in any
      // round can show it without carrying it match to match, and so a TD can
      // check the draw against the field rather than against the bracket.
      draw.seedByUid.forEach((uid, seed) {
        final Map<String, dynamic>? participant = participantByUid[uid];
        if (participant == null) return;
        participant['seed'] = seed;
        for (final dynamic m in (participant['members'] as List?) ?? const []) {
          if (m is! Map) continue;
          final String memberUid = (m['uid'] ?? '').toString();
          if (memberUid.isEmpty) continue;
          seedWrites['_players/$memberUid/bracketSeed'] = seed;
          // Each player's own rating as it stood, which is what explains the
          // seed on a card. Null for a placement draw, where rating decided
          // nothing.
          seedWrites['_players/$memberUid/bracketSeedRating'] =
              drawMode == BracketDrawMode.rating ? ratings[memberUid] : null;
        }
      });

      for (final List<String?> pair in draw.pairs) {
        firstRoundPairs.add(<Map<String, dynamic>?>[
          pair[0] == null ? null : participantByUid[pair[0]!],
          pair[1] == null ? null : participantByUid[pair[1]!],
        ]);
      }
    } else {
      participants.shuffle(rng);
      size = BracketSeedingService.nextPowerOfTwo(participants.length);
      for (int i = 0; i < participants.length; i++) {
        final String uid = (participants[i]['uid'] ?? '').toString();
        if (uid.isEmpty) continue;
        rankByUid[uid] = (participants[i]['seed'] as int?) ?? (i + 1);
      }
      // An unseeded draw carries no seed to report, so anything left over from
      // an earlier seeded generation is cleared rather than left to mislead.
      for (final p in participants) {
        for (final dynamic m in (p['members'] as List?) ?? const []) {
          if (m is! Map) continue;
          final String memberUid = (m['uid'] ?? '').toString();
          if (memberUid.isEmpty) continue;
          seedWrites['_players/$memberUid/bracketSeed'] = null;
          seedWrites['_players/$memberUid/bracketSeedRating'] = null;
        }
      }

      // The shuffled order stands in for seeds, laid out like a seeded draw,
      // so byes spread one per match instead of piling up at the end (where
      // two byes would meet each other and a later walkover would face BYE).
      final List<Map<String, dynamic>?> slots = <Map<String, dynamic>?>[
        for (final int seed in BracketSeedingService.placementOrder(size))
          seed <= participants.length ? participants[seed - 1] : null,
      ];
      for (int i = 0; i < size; i += 2) {
        firstRoundPairs.add(<Map<String, dynamic>?>[slots[i], slots[i + 1]]);
      }
    }

    final int totalRounds = max(1, (log(size) / ln2).round());

    final List<Map<String, dynamic>> rounds = <Map<String, dynamic>>[];
    for (int r = 0; r < totalRounds; r++) {
      final int matchCount = size ~/ (1 << (r + 1));
      rounds.add(<String, dynamic>{
        'index': r,
        'name': _bracketRoundName(totalRounds, r),
        'matches': List.generate(matchCount, (m) {
          final String letter = _bracketRoundLetter(r);
          final String matchNo = (m + 1).toString().padLeft(2, '0');
          final String canonicalId = 'm-$letter$matchNo';
          return <String, dynamic>{
            'matchId': canonicalId,
            'dbId': canonicalId,
            'code': null,
            'playerAId': null,
            'playerBId': null,
            'playerASlot': null,
            'playerBSlot': null,
            'sourceA': null,
            'sourceB': null,
            'winnerOfA': null,
            'winnerOfB': null,
            'nextMatchId': null,
            'nextMatchCode': null,
            'nextSlot': null,
            'parentMatchDbId': null,
            'parentSlot': null,
            'scoreA': null,
            'scoreB': null,
            'winnerId': null,
            'status': 'pending',
          };
        }),
      });
    }

    final List<dynamic> firstRound = rounds.first['matches'] as List<dynamic>;
    for (int i = 0; i < firstRound.length; i++) {
      final Map<String, dynamic> match = Map<String, dynamic>.from(
        firstRound[i] as Map,
      );
      final List<Map<String, dynamic>?> pair = firstRoundPairs[i];
      final Map<String, dynamic>? aP = pair[0];
      final Map<String, dynamic>? bP = pair[1];
      final String? a = aP?['uid']?.toString();
      final String? b = bP?['uid']?.toString();
      final int aSeed =
          (aP?['seed'] as int?) ??
          (a != null ? (rankByUid[a] ?? (i * 2 + 1)) : 0);
      final int bSeed =
          (bP?['seed'] as int?) ??
          (b != null ? (rankByUid[b] ?? (i * 2 + 2)) : 0);
      match['playerAId'] = a;
      match['playerBId'] = b;
      match['playerASlot'] = (a != null && a.isNotEmpty && aSeed > 0)
          ? 'S$aSeed'
          : 'BYE';
      match['playerBSlot'] = (b != null && b.isNotEmpty && bSeed > 0)
          ? 'S$bSeed'
          : 'BYE';
      firstRound[i] = match;
    }
    rounds.first['matches'] = firstRound;

    final Map<String, Map<String, dynamic>> participantById =
        <String, Map<String, dynamic>>{
          for (final p in participants)
            (p['uid']?.toString() ?? ''): Map<String, dynamic>.from(p),
        };

    _ensureBracketMetadata(rounds);
    _rebuildBracketProgression(rounds, playersMap, displayNameForUid);

    Map<String, dynamic> sidePayload(String? uid, String slotLabel) {
      final String normalizedUid = (uid == null || uid.isEmpty) ? '' : uid;
      final bool isBye = slotLabel.toUpperCase() == 'BYE';
      final String finalUid = normalizedUid.isNotEmpty
          ? normalizedUid
          : (isBye ? 'BYE' : '');
      final Map<String, dynamic>? participant = participantById[finalUid];
      final String displayName = finalUid == 'BYE'
          ? 'BYE'
          : (participant?['displayName']?.toString().trim().isNotEmpty == true
                ? participant!['displayName'].toString().trim()
                : (finalUid.isEmpty
                      ? slotLabel
                      : displayNameForUid(playersMap, finalUid)));
      final List<Map<String, dynamic>> members =
          (participant?['members'] as List?)
              ?.whereType<Map>()
              .map((m) => Map<String, dynamic>.from(m))
              .toList() ??
          <Map<String, dynamic>>[
            <String, dynamic>{
              'uid': finalUid,
              'displayName': displayName,
              'sequences': <int>[],
            },
          ];
      return <String, dynamic>{
        'uid': finalUid,
        'displayName': displayName,
        'sequences': <int>[],
        'score': 0,
        'winner': false,
        'members': members,
      };
    }

    final Map<String, dynamic> matchesTree = <String, dynamic>{};
    for (int r = 0; r < rounds.length; r++) {
      final List<dynamic> roundMatches =
          rounds[r]['matches'] as List<dynamic>? ?? const [];
      final Map<String, dynamic> roundMap = <String, dynamic>{};
      for (final dynamic raw in roundMatches) {
        if (raw is! Map) continue;
        final Map<String, dynamic> m = Map<String, dynamic>.from(raw);
        final String matchId = m['matchId']?.toString() ?? '';
        if (matchId.isEmpty) continue;

        final String? aId = m['playerAId']?.toString();
        final String? bId = m['playerBId']?.toString();
        final String slotA = m['playerASlot']?.toString() ?? '';
        final String slotB = m['playerBSlot']?.toString() ?? '';
        final Map<String, dynamic> p1 = sidePayload(aId, slotA);
        final Map<String, dynamic> p2 = sidePayload(bId, slotB);

        final String uid1 = p1['uid']?.toString() ?? '';
        final String uid2 = p2['uid']?.toString() ?? '';
        final bool isByeMatch = uid1 == 'BYE' || uid2 == 'BYE';
        if (uid1 == 'BYE' && uid2.isNotEmpty && uid2 != 'BYE') {
          p2['winner'] = true;
        } else if (uid2 == 'BYE' && uid1.isNotEmpty && uid1 != 'BYE') {
          p1['winner'] = true;
        }

        roundMap[matchId] = <String, dynamic>{
          'id': matchId,
          'shortId': m['humanShortId']?.toString() ?? m['code']?.toString(),
          'roundIndex': r,
          'sourceA': m['sourceA'],
          'sourceB': m['sourceB'],
          'winnerOfA': m['winnerOfA'],
          'winnerOfB': m['winnerOfB'],
          'nextMatchId': m['nextMatchId'],
          'nextMatchCode': m['nextMatchCode'],
          'nextSlot': m['nextSlot'],
          'player1': p1,
          'player2': p2,
          // Later rounds have empty slots; propagation sets the starter once
          // both sides are known.
          'starterUid': flipCornholeStarter(uid1, uid2, rng),
          'finished': isByeMatch,
          'started': true,
          'number': m['matchNumber'],
        };
      }
      matchesTree['$r'] = roundMap;
    }

    return <String, Object?>{
      ...seedWrites,
      // The event records how it was drawn, so the bracket can say so later
      // without anyone having to infer it from the seeds.
      'seedingEnabled': applySeeding,
      'drawMode': drawMode.name,
      'matches': matchesTree,
      // Match ids repeat from draw to draw.
      bracketStatsSavedField: null,
      'status': 'bracket_generated',
      'started': true,
      'currentRound': 1,
      'registration': false,
    };
  }

  String _bracketRoundName(int totalRounds, int roundIndex) {
    final int fromFinal = totalRounds - 1 - roundIndex;
    if (fromFinal <= 0) return 'Final';
    if (fromFinal == 1) return 'Semifinal';
    if (fromFinal == 2) return 'Quarterfinal';
    return 'Round of ${1 << (fromFinal + 1)}';
  }

  String _bracketRoundLetter(int roundIndex) {
    final int index = roundIndex + 1;
    if (index <= 26) {
      return String.fromCharCode(64 + index);
    }
    final int first = ((index - 1) ~/ 26) - 1;
    final int second = (index - 1) % 26;
    return '${String.fromCharCode(65 + first)}${String.fromCharCode(65 + second)}';
  }

  void _ensureBracketMetadata(List<Map<String, dynamic>> rounds) {
    for (int r = 0; r < rounds.length; r++) {
      final List<dynamic> matches =
          rounds[r]['matches'] as List<dynamic>? ?? <dynamic>[];
      for (int m = 0; m < matches.length; m++) {
        final Map<String, dynamic> match = Map<String, dynamic>.from(
          matches[m] as Map,
        );
        final String letter = _bracketRoundLetter(r);
        final int matchNo = m + 1;
        final String shortId = '$letter$matchNo';
        final String dbId = 'm-$letter${matchNo.toString().padLeft(2, '0')}';

        match['humanShortId'] ??= shortId;
        match['dbId'] ??= dbId;
        match['matchId'] ??= match['dbId'];
        match['code'] ??= match['humanShortId'];
        match['index'] ??= m;
        match['roundIndex'] ??= r + 1;
        match['matchNumber'] ??= matchNo;
        match['status'] ??= 'pending';
        matches[m] = match;
      }
      rounds[r]['matches'] = matches;
    }

    for (int r = 0; r < rounds.length; r++) {
      final List<dynamic> matches =
          rounds[r]['matches'] as List<dynamic>? ?? <dynamic>[];
      for (int m = 0; m < matches.length; m++) {
        final Map<String, dynamic> match = Map<String, dynamic>.from(
          matches[m] as Map,
        );
        if (r < rounds.length - 1) {
          final List<dynamic> nextMatches =
              rounds[r + 1]['matches'] as List<dynamic>? ?? <dynamic>[];
          final Map<String, dynamic> next = Map<String, dynamic>.from(
            nextMatches[m ~/ 2] as Map,
          );
          match['nextMatchId'] = next['matchId'];
          match['nextMatchCode'] = next['humanShortId'] ?? next['code'];
          match['nextSlot'] = m.isEven ? 'A' : 'B';
          match['parentMatchDbId'] = next['dbId'];
          match['parentSlot'] = m.isEven ? 'A' : 'B';
        } else {
          match['nextMatchId'] = null;
          match['nextMatchCode'] = null;
          match['nextSlot'] = null;
          match['parentMatchDbId'] = null;
          match['parentSlot'] = null;
        }

        if (r > 0) {
          final List<dynamic> prevMatches =
              rounds[r - 1]['matches'] as List<dynamic>? ?? <dynamic>[];
          final Map<String, dynamic> prevA = Map<String, dynamic>.from(
            prevMatches[m * 2] as Map,
          );
          final Map<String, dynamic> prevB = Map<String, dynamic>.from(
            prevMatches[m * 2 + 1] as Map,
          );
          final String srcA =
              prevA['humanShortId']?.toString() ?? prevA['code'].toString();
          final String srcB =
              prevB['humanShortId']?.toString() ?? prevB['code'].toString();
          match['sourceA'] = srcA;
          match['sourceB'] = srcB;
          match['winnerOfA'] = prevA['dbId'];
          match['winnerOfB'] = prevB['dbId'];
          match['playerASlot'] = 'Winner $srcA';
          match['playerBSlot'] = 'Winner $srcB';
        } else {
          match['sourceA'] = null;
          match['sourceB'] = null;
          match['winnerOfA'] = null;
          match['winnerOfB'] = null;
          match['playerASlot'] ??= match['playerAId'] == null
              ? 'BYE'
              : match['playerASlot'];
          match['playerBSlot'] ??= match['playerBId'] == null
              ? 'BYE'
              : match['playerBSlot'];
        }
        matches[m] = match;
      }
      rounds[r]['matches'] = matches;
    }
  }

  void _rebuildBracketProgression(
    List<Map<String, dynamic>> rounds,
    Map<String, dynamic> playersMap,
    String Function(Map<String, dynamic> playersMap, String? uid)
    displayNameForUid,
  ) {
    if (rounds.isEmpty) return;

    for (int r = 1; r < rounds.length; r++) {
      final List<dynamic> matches =
          rounds[r]['matches'] as List<dynamic>? ?? <dynamic>[];
      for (int m = 0; m < matches.length; m++) {
        final Map<String, dynamic> match = Map<String, dynamic>.from(
          matches[m] as Map,
        );
        final String sourceA = match['sourceA']?.toString().trim() ?? '';
        final String sourceB = match['sourceB']?.toString().trim() ?? '';
        match['playerAId'] = null;
        match['playerBId'] = null;
        if (sourceA.isNotEmpty) {
          match['playerASlot'] = 'Winner $sourceA';
        }
        if (sourceB.isNotEmpty) {
          match['playerBSlot'] = 'Winner $sourceB';
        }
        if (match['status'] == 'bye') {
          match['status'] = 'pending';
          match['winnerId'] = null;
        }
        matches[m] = match;
      }
      rounds[r]['matches'] = matches;
    }

    for (int r = 0; r < rounds.length; r++) {
      final List<dynamic> matches =
          rounds[r]['matches'] as List<dynamic>? ?? <dynamic>[];
      for (int m = 0; m < matches.length; m++) {
        final Map<String, dynamic> match = Map<String, dynamic>.from(
          matches[m] as Map,
        );
        _normalizeBracketMatch(match);
        matches[m] = match;

        if (r >= rounds.length - 1) continue;
        final String? winner = match['winnerId']?.toString();
        final String? nextMatchId = match['nextMatchId']?.toString();
        final String slot = (match['nextSlot']?.toString() ?? 'A')
            .toUpperCase();
        if (winner == null || winner.isEmpty || nextMatchId == null) {
          continue;
        }

        final List<dynamic> nextMatches =
            rounds[r + 1]['matches'] as List<dynamic>? ?? <dynamic>[];
        for (int i = 0; i < nextMatches.length; i++) {
          final Map<String, dynamic> next = Map<String, dynamic>.from(
            nextMatches[i] as Map,
          );
          if (next['matchId']?.toString() != nextMatchId) continue;
          final String winnerName = displayNameForUid(playersMap, winner);
          if (slot == 'A') {
            next['playerAId'] = winner;
            next['playerASlot'] = winnerName;
          } else {
            next['playerBId'] = winner;
            next['playerBSlot'] = winnerName;
          }
          nextMatches[i] = next;
          break;
        }
        rounds[r + 1]['matches'] = nextMatches;
      }
      rounds[r]['matches'] = matches;
    }
  }

  void _normalizeBracketMatch(Map<String, dynamic> match) {
    final String? a = match['playerAId']?.toString();
    final String? b = match['playerBId']?.toString();
    final String slotA = match['playerASlot']?.toString().trim() ?? '';
    final String slotB = match['playerBSlot']?.toString().trim() ?? '';
    final bool slotAIsBye = slotA.toUpperCase() == 'BYE';
    final bool slotBIsBye = slotB.toUpperCase() == 'BYE';
    final bool slotAIsWinnerRef = slotA.startsWith('Winner ');
    final bool slotBIsWinnerRef = slotB.startsWith('Winner ');
    final bool aPresent = a != null && a.isNotEmpty;
    final bool bPresent = b != null && b.isNotEmpty;

    if (!aPresent && !bPresent) {
      match['winnerId'] = null;
      final bool bothBye = slotAIsBye && slotBIsBye;
      match['status'] = bothBye ? 'bye' : 'pending';
      return;
    }

    if (aPresent && !bPresent) {
      if (slotBIsBye && !slotBIsWinnerRef) {
        match['winnerId'] = a;
        match['status'] = 'bye';
        match['playerBSlot'] = 'BYE';
        match['scoreA'] ??= 0;
        match['scoreB'] ??= 0;
      } else {
        match['winnerId'] = null;
        match['status'] = 'pending';
      }
      return;
    }

    if (!aPresent && bPresent) {
      if (slotAIsBye && !slotAIsWinnerRef) {
        match['winnerId'] = b;
        match['status'] = 'bye';
        match['playerASlot'] = 'BYE';
        match['scoreA'] ??= 0;
        match['scoreB'] ??= 0;
      } else {
        match['winnerId'] = null;
        match['status'] = 'pending';
      }
      return;
    }

    final String? winner = match['winnerId']?.toString();
    if (winner == null || winner.isEmpty || (winner != a && winner != b)) {
      match['winnerId'] = null;
      if (match['status'] == 'bye') {
        match['status'] = 'pending';
      } else if (match['status'] != 'walkover' && match['status'] != 'done') {
        match['status'] = 'pending';
      }
      return;
    }

    if (match['status'] != 'walkover' && match['status'] != 'bye') {
      match['status'] = 'done';
    }
  }
}
