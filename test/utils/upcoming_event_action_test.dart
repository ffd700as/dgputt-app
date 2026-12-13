import 'package:dgputt/models/single_event_models.dart';
import 'package:dgputt/utils/upcoming_event_action.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final DateTime now = DateTime(2026, 9, 6, 12);

  SingleEventInstance event({
    DateTime? date,
    bool checkIn = false,
    bool registration = true,
    bool started = false,
    bool finished = false,
    int? limit,
    int playerCount = 0,
  }) {
    return SingleEventInstance(
      id: 'event1',
      title: 'League night',
      date: (date ?? now.add(const Duration(days: 3))).toIso8601String(),
      checkIn: checkIn,
      registration: registration,
      started: started,
      finished: finished,
      limit: limit,
      playerCount: playerCount,
    );
  }

  UpcomingEventAction resolve(
    SingleEventInstance e, {
    bool registered = false,
    bool checkedIn = false,
  }) => resolveUpcomingEventAction(
    event: e,
    registered: registered,
    checkedIn: checkedIn,
    now: now,
  );

  group('not registered', () {
    test('offers Register while registration is open', () {
      expect(resolve(event()), UpcomingEventAction.register);
    });

    test('offers nothing when registration is closed', () {
      expect(resolve(event(registration: false)), UpcomingEventAction.none);
    });

    test('offers nothing when the event is full', () {
      expect(
        resolve(event(limit: 20, playerCount: 20)),
        UpcomingEventAction.none,
      );
    });

    test('ignores the no-limit sentinel', () {
      expect(
        resolve(event(limit: 9999999, playerCount: 40)),
        UpcomingEventAction.register,
      );
    });

    test('reports Ongoing rather than Register once started', () {
      expect(resolve(event(started: true)), UpcomingEventAction.ongoing);
    });

    test('reports Finished rather than Register', () {
      expect(
        resolve(event(started: true, finished: true)),
        UpcomingEventAction.finished,
      );
    });
  });

  group('registered', () {
    test('offers Check In inside the quarter hour before the start', () {
      expect(
        resolve(
          event(date: now.add(const Duration(minutes: 10)), checkIn: true),
          registered: true,
        ),
        UpcomingEventAction.checkIn,
      );
    });

    test('offers Check In once the event has started', () {
      expect(
        resolve(
          event(
            date: now.subtract(const Duration(hours: 1)),
            checkIn: true,
            started: true,
          ),
          registered: true,
        ),
        UpcomingEventAction.checkIn,
      );
    });

    test('offers nothing before the check-in window opens', () {
      expect(
        resolve(
          event(date: now.add(const Duration(hours: 5)), checkIn: true),
          registered: true,
        ),
        UpcomingEventAction.none,
      );
    });

    test('offers nothing when the event has no check-in', () {
      expect(resolve(event(), registered: true), UpcomingEventAction.none);
    });

    test('reports Ongoing once checked in and started', () {
      expect(
        resolve(
          event(
            date: now.subtract(const Duration(hours: 1)),
            checkIn: true,
            started: true,
          ),
          registered: true,
          checkedIn: true,
        ),
        UpcomingEventAction.ongoing,
      );
    });

    test('reports Finished even when check-in is still open', () {
      expect(
        resolve(
          event(
            date: now.subtract(const Duration(minutes: 30)),
            checkIn: true,
            started: true,
            finished: true,
          ),
          registered: true,
        ),
        UpcomingEventAction.finished,
      );
    });

    test('reports Finished when the event is over', () {
      expect(
        resolve(
          event(started: true, finished: true, checkIn: true),
          registered: true,
        ),
        UpcomingEventAction.finished,
      );
    });
  });
}
