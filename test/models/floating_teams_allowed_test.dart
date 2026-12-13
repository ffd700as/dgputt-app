import 'package:dgputt/models/league_event_enums.dart';
import 'package:flutter_test/flutter_test.dart';

/// Floating teams are offered only on classic cornhole events, and the create
/// and edit forms both decide what to show from this one rule.
///
/// It is worth pinning because getting it wrong crashes rather than misbehaves.
/// A dropdown whose selected value has no matching item throws, so an event
/// carrying a float pairing its format no longer allows took down the create
/// event form on open.
void main() {
  group('floatingTeamsAllowed', () {
    test('allows floating teams on a classic cornhole event', () {
      expect(
        floatingTeamsAllowed(
          format: EventFormat.cornhole,
          type: EventType.classic,
        ),
        isTrue,
      );
    });

    test('refuses every other format, even when classic', () {
      for (final EventFormat format in EventFormat.values) {
        if (format == EventFormat.cornhole) continue;
        expect(
          floatingTeamsAllowed(format: format, type: EventType.classic),
          isFalse,
          reason: '$format should not offer floating teams',
        );
      }
    });

    test('refuses every other type, even when cornhole', () {
      for (final EventType type in EventType.values) {
        if (type == EventType.classic) continue;
        expect(
          floatingTeamsAllowed(format: EventFormat.cornhole, type: type),
          isFalse,
          reason: '$type should not offer floating teams',
        );
      }
    });

    test('refuses when either is unknown', () {
      expect(
        floatingTeamsAllowed(format: null, type: EventType.classic),
        isFalse,
      );
      expect(
        floatingTeamsAllowed(format: EventFormat.cornhole, type: null),
        isFalse,
      );
      expect(floatingTeamsAllowed(), isFalse);
    });
  });
}
