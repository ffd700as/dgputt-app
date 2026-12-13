import 'package:dgputt/services/compete/rating/field_rating_service.dart';
import 'package:flutter_test/flutter_test.dart';

const String hashA = 'aaaa1111';
const String hashB = 'bbbb2222';

FieldRatingClaimState claim({
  String status = '',
  String resultsHash = '',
  bool summariesWritten = false,
  Map<String, bool> players = const <String, bool>{},
}) {
  return FieldRatingClaimState.fromClaim(<dynamic, dynamic>{
    if (status.isNotEmpty) 'status': status,
    if (resultsHash.isNotEmpty) 'resultsHash': resultsHash,
    if (summariesWritten) 'summariesWritten': true,
    if (players.isNotEmpty)
      'players': <dynamic, dynamic>{
        for (final MapEntry<String, bool> e in players.entries)
          e.key: <dynamic, dynamic>{'applied': e.value},
      },
  });
}

void main() {
  group('a round that has never been rated', () {
    test('is neither a no-op, a correction nor a resume', () {
      final state = claim();
      expect(state.isApplied, isFalse);
      expect(state.isNoOpFor(hashA), isFalse);
      expect(state.isCorrectionFor(hashA), isFalse);
      expect(state.isResumeFor(hashA), isFalse);
      expect(state.appliedUids, isEmpty);
      expect(state.summariesWritten, isFalse);
    });
  });

  group('re-finish with no score edits', () {
    test('is a no-op once the summaries are written', () {
      final state = claim(
        status: 'applied',
        resultsHash: hashA,
        summariesWritten: true,
        players: <String, bool>{'a': true, 'b': true},
      );
      expect(state.isNoOpFor(hashA), isTrue);
      expect(state.summariesWritten, isTrue);
      expect(state.isCorrectionFor(hashA), isFalse);
    });

    test('still needs a backfill when the summaries never landed', () {
      final state = claim(
        status: 'applied',
        resultsHash: hashA,
        players: <String, bool>{'a': true, 'b': true},
      );
      expect(state.isNoOpFor(hashA), isTrue);
      expect(state.summariesWritten, isFalse);
    });
  });

  group('re-finish after a score edit', () {
    test('is a correction, not a no-op', () {
      final state = claim(
        status: 'applied',
        resultsHash: hashA,
        summariesWritten: true,
        players: <String, bool>{'a': true, 'b': true},
      );
      expect(state.isNoOpFor(hashB), isFalse);
      expect(state.isCorrectionFor(hashB), isTrue);
      expect(state.isResumeFor(hashB), isFalse);
      // Everyone credited must be unwound, including players the new result
      // no longer contains.
      expect(state.appliedUids, <String>{'a', 'b'});
    });
  });

  group('a run that died partway', () {
    test('resumes from the unapplied players for the same scores', () {
      final state = claim(
        status: 'applying',
        resultsHash: hashA,
        players: <String, bool>{'a': true, 'b': false, 'c': true},
      );
      expect(state.isApplied, isFalse);
      expect(state.isNoOpFor(hashA), isFalse);
      expect(state.isResumeFor(hashA), isTrue);
      expect(state.appliedUids, <String>{'a', 'c'});
    });

    test('is a correction, not a resume, if the scores also changed', () {
      final state = claim(
        status: 'applying',
        resultsHash: hashA,
        players: <String, bool>{'a': true},
      );
      expect(state.isCorrectionFor(hashB), isTrue);
      expect(state.isResumeFor(hashB), isFalse);
    });
  });

  test('a malformed players node yields no applied uids', () {
    expect(
      FieldRatingClaimState.fromClaim(<dynamic, dynamic>{
        'status': 'applied',
        'players': 'not a map',
      }).appliedUids,
      isEmpty,
    );
    expect(
      FieldRatingClaimState.fromClaim(<dynamic, dynamic>{
        'players': <dynamic, dynamic>{'a': 'not a map'},
      }).appliedUids,
      isEmpty,
    );
  });
}
