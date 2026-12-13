import 'package:dgputt/models/check_in_mode.dart';
import 'package:dgputt/models/league_models.dart';
import 'package:dgputt/models/single_event_models.dart';
import 'package:dgputt/utils/upcoming_event_action.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('CheckInMode.parse', () {
    test('reads a stored mode', () {
      expect(
        CheckInMode.parse('admin', legacyCheckIn: false),
        CheckInMode.admin,
      );
      expect(CheckInMode.parse('auto', legacyCheckIn: true), CheckInMode.auto);
    });

    test('falls back to the legacy flag for older events', () {
      expect(CheckInMode.parse(null, legacyCheckIn: true), CheckInMode.player);
      expect(CheckInMode.parse(null, legacyCheckIn: false), CheckInMode.none);
      expect(
        CheckInMode.parse('nonsense', legacyCheckIn: true),
        CheckInMode.player,
      );
    });
  });

  test('only player and auto let players check themselves in', () {
    expect(CheckInMode.none.playersCheckInThemselves, isFalse);
    expect(CheckInMode.player.playersCheckInThemselves, isTrue);
    expect(CheckInMode.admin.playersCheckInThemselves, isFalse);
    expect(CheckInMode.auto.playersCheckInThemselves, isTrue);
    expect(CheckInMode.none.requiresCheckIn, isFalse);
    expect(CheckInMode.admin.requiresCheckIn, isTrue);
  });

  test('an event writes the flag its mode implies', () {
    final LeagueEvent event = LeagueEvent(checkInMode: CheckInMode.admin);
    final Map<String, dynamic> json = event.toJson();
    expect(json['checkInMode'], 'admin');
    expect(json['checkIn'], isTrue);
  });

  test('admin check-in offers players no Check In shortcut', () {
    final DateTime start = DateTime(2026, 11, 1, 18);
    SingleEventInstance event(CheckInMode mode) => SingleEventInstance(
      date: start.toIso8601String(),
      checkInMode: mode,
      checkIn: mode.requiresCheckIn,
    );
    final DateTime now = start.subtract(const Duration(minutes: 5));

    expect(
      upcomingEventCheckInOpen(event: event(CheckInMode.admin), now: now),
      isFalse,
    );
    expect(
      upcomingEventCheckInOpen(event: event(CheckInMode.auto), now: now),
      isTrue,
    );
  });
}
