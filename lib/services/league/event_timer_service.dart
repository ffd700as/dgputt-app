import 'dart:async';

import 'package:flutter/widgets.dart';

class EventTimerService {
  Timer? checkInStartTimer;
  Timer? checkInEndTimer;
  Timer? countdownTimer;
  Duration remainingTime = Duration.zero;

  void startCountdown({
    required DateTime? eventDate,
    required bool ongoing,
    required VoidCallback onNotify,
  }) {
    _updateRemainingTime(
      eventDate: eventDate,
      ongoing: ongoing,
      onNotify: onNotify,
    );
    countdownTimer?.cancel();
    countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _updateRemainingTime(
        eventDate: eventDate,
        ongoing: ongoing,
        onNotify: onNotify,
      );
    });
  }

  void _updateRemainingTime({
    required DateTime? eventDate,
    required bool ongoing,
    required VoidCallback onNotify,
  }) {
    if (eventDate == null) return;
    final now = DateTime.now();
    final Duration diff = eventDate.difference(now);
    _setRemainingTime(duration: diff, ongoing: ongoing, onNotify: onNotify);
  }

  void _setRemainingTime({
    required Duration duration,
    required bool ongoing,
    required VoidCallback onNotify,
  }) {
    remainingTime = duration;
    if (ongoing) {
      remainingTime = Duration.zero;
      countdownTimer?.cancel();
    }
    onNotify();
  }

  void setupEventTimer({
    required DateTime? eventDate,
    required bool isFlexEvent,
    required bool started,
    required bool ongoing,
    required bool finished,
    required bool checkInEnabled,
    required VoidCallback onMarkOngoing,
    required VoidCallback onNotify,
    required void Function(bool) setShowCheckIn,
  }) {
    // Cancel any existing timers
    checkInStartTimer?.cancel();
    checkInEndTimer?.cancel();
    countdownTimer?.cancel();

    // Default to hidden until proven otherwise
    setShowCheckIn(false);

    if (eventDate == null) {
      onNotify();
      return;
    }

    final DateTime now = DateTime.now();
    final DateTime checkInStart = eventDate.subtract(
      const Duration(minutes: 15),
    );

    bool isInCheckInWindow(DateTime ts) =>
        checkInEnabled &&
        !finished &&
        ts.isAfter(checkInStart) &&
        ts.isBefore(eventDate);

    final bool beforeEvent = now.isBefore(eventDate);
    final bool inWindow = isInCheckInWindow(now);
    final bool allowAfterStart =
        checkInEnabled &&
        !finished &&
        (started || ongoing || now.isAfter(eventDate));

    setShowCheckIn(inWindow || allowAfterStart);
    onNotify();

    if (checkInEnabled && !finished) {
      // Schedule showing when window opens (pre-start)
      if (now.isBefore(checkInStart)) {
        final Duration untilOpen = checkInStart.difference(now);
        checkInStartTimer = Timer(untilOpen, () {
          setShowCheckIn(true);
          onNotify();
        });
      }

      // Schedule behavior at start time
      if (beforeEvent) {
        final Duration untilStart = eventDate.difference(now);
        checkInEndTimer = Timer(untilStart, () {
          // After start we rely on allowAfterStart; keep visible if still enabled.
          setShowCheckIn(checkInEnabled && !finished);
          onNotify();
        });
      }
    }
  }

  void cancelTimers() {
    checkInStartTimer?.cancel();
    checkInEndTimer?.cancel();
    countdownTimer?.cancel();
  }
}
