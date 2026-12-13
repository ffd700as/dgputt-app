import 'package:dgputt/screens/league/views/event/components/td_tools/finish_event_flow.dart';
import 'package:dgputt/services/league/field_results_rating_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('a finish that rated nothing says why', () {
    test('rating switched off is named, not silent', () {
      final message = finishOutcomeMessage(
        const FieldRatingRunSummary.notRated(
          FieldRatingSkipReason.ratingDisabled,
        ),
      );
      expect(message, contains('Putting rating is off'));
    });

    test('nothing played yet is named', () {
      expect(
        finishOutcomeMessage(
          const FieldRatingRunSummary.notRated(
            FieldRatingSkipReason.noPlayedRounds,
          ),
        ),
        contains('no finished rounds'),
      );
    });

    test('a format with no required putts is named', () {
      expect(
        finishOutcomeMessage(
          const FieldRatingRunSummary.notRated(
            FieldRatingSkipReason.noRequiredPutts,
          ),
        ),
        contains('no required putts'),
      );
    });

    test('a cornhole or bracket event just confirms the finish', () {
      final message = finishOutcomeMessage(
        const FieldRatingRunSummary.notRated(
          FieldRatingSkipReason.notFieldEvent,
        ),
      );
      expect(message, 'Event finished.');
    });

    test('every reason produces a message, none is empty', () {
      for (final FieldRatingSkipReason reason in FieldRatingSkipReason.values) {
        expect(
          finishOutcomeMessage(FieldRatingRunSummary.notRated(reason)),
          isNotEmpty,
          reason: 'no message for $reason',
        );
      }
    });
  });

  group('a finish that did rate', () {
    test('counts the players and rounds, pluralised', () {
      expect(
        finishOutcomeMessage(
          const FieldRatingRunSummary(
            ratingEnabled: true,
            roundsRated: 2,
            playersRated: 24,
          ),
        ),
        'Ratings updated for 24 players across 2 rounds.',
      );
      expect(
        finishOutcomeMessage(
          const FieldRatingRunSummary(
            ratingEnabled: true,
            roundsRated: 1,
            playersRated: 1,
          ),
        ),
        'Ratings updated for 1 player across 1 round.',
      );
    });

    test('a re-finish with nothing changed says the ratings already stood', () {
      expect(
        finishOutcomeMessage(
          const FieldRatingRunSummary(
            ratingEnabled: true,
            roundsRated: 0,
            playersRated: 0,
          ),
        ),
        contains('already up to date'),
      );
    });
  });
}
