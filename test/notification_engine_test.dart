import 'package:flutter_test/flutter_test.dart';

import 'package:LingoMate/engines/notification/notification_ids.dart';
import 'package:LingoMate/engines/notification/notification_payloads.dart';
import 'package:LingoMate/engines/notification/notification_prefs.dart';
import 'package:LingoMate/shared/session/session_store.dart';

void main() {
  group('NotificationPrefs', () {
    test('clamps notificationsPerHour to 1–12', () {
      expect(
        const NotificationPrefs(notificationsPerHour: 0).clampedPerHour,
        1,
      );
      expect(
        const NotificationPrefs(notificationsPerHour: 99).clampedPerHour,
        12,
      );
      expect(
        const NotificationPrefs(notificationsPerHour: 3).clampedPerHour,
        3,
      );
    });

    test('active window respects start/end (same day)', () {
      const prefs = NotificationPrefs(
        startHour: 9,
        startMinute: 0,
        endHour: 17,
        endMinute: 0,
      );
      expect(prefs.isWithinActiveWindow(DateTime(2026, 1, 1, 8, 59)), isFalse);
      expect(prefs.isWithinActiveWindow(DateTime(2026, 1, 1, 9, 0)), isTrue);
      expect(prefs.isWithinActiveWindow(DateTime(2026, 1, 1, 16, 59)), isTrue);
      expect(prefs.isWithinActiveWindow(DateTime(2026, 1, 1, 17, 0)), isFalse);
    });

    test('short sub-hour windows still contain their minutes', () {
      const prefs = NotificationPrefs(
        startHour: 9,
        startMinute: 45,
        endHour: 10,
        endMinute: 0,
      );
      expect(prefs.isWithinActiveWindow(DateTime(2026, 1, 1, 9, 44)), isFalse);
      expect(prefs.isWithinActiveWindow(DateTime(2026, 1, 1, 9, 45)), isTrue);
      expect(prefs.isWithinActiveWindow(DateTime(2026, 1, 1, 9, 59)), isTrue);
      expect(prefs.isWithinActiveWindow(DateTime(2026, 1, 1, 10, 0)), isFalse);
    });

    test('nextAllowedTime jumps to window start outside quiet/active bounds',
        () {
      const prefs = NotificationPrefs(
        startHour: 8,
        startMinute: 30,
        endHour: 20,
        endMinute: 0,
      );
      final before = DateTime(2026, 3, 1, 7, 0);
      final next = prefs.nextAllowedTime(before);
      expect(next.hour, 8);
      expect(next.minute, 30);

      final after = DateTime(2026, 3, 1, 21, 0);
      final nextDay = prefs.nextAllowedTime(after);
      expect(nextDay.day, 2);
      expect(nextDay.hour, 8);
    });

    test('fromMap defaults pushNotifications to false (opt-in)', () {
      final prefs = NotificationPrefs.fromMap(const {});
      expect(prefs.enabled, isFalse);
    });
  });

  group('NotificationPayloads', () {
    test('parses continue deep links with session kinds', () {
      final hangman = NotificationPayloads.parse(
        NotificationPayloads.continueSession(
          SessionKinds.forGame('hangman'),
          sessionId: 'abc',
        ),
      );
      expect(hangman?.type, NotificationRouteType.continueSession);
      expect(hangman?.sessionKind, 'game_hangman');
      expect(hangman?.sessionId, 'abc');

      final review = NotificationPayloads.parse(
        NotificationPayloads.continueSession(SessionKinds.review),
      );
      expect(review?.sessionKind, 'review');

      final practice = NotificationPayloads.parse(
        NotificationPayloads.continueSession(SessionKinds.practice),
      );
      expect(practice?.sessionKind, 'practice');
    });

    test('parses retention / weekly / streak / vocab', () {
      expect(
        NotificationPayloads.parse(NotificationPayloads.retentionDue)?.type,
        NotificationRouteType.retentionDue,
      );
      expect(
        NotificationPayloads.parse(NotificationPayloads.weeklyPuzzle)?.type,
        NotificationRouteType.weeklyPuzzle,
      );
      expect(
        NotificationPayloads.parse(NotificationPayloads.streak)?.type,
        NotificationRouteType.streak,
      );
      expect(
        NotificationPayloads.parse(NotificationPayloads.vocab)?.type,
        NotificationRouteType.vocab,
      );
    });
  });

  group('NotificationIds', () {
    test('maps continuation kinds to stable ids', () {
      expect(
        NotificationIds.continuationForKind(SessionKinds.review),
        NotificationIds.continuationReview,
      );
      expect(
        NotificationIds.continuationForKind(SessionKinds.forGame('hangman')),
        NotificationIds.continuationHangman,
      );
      expect(
        NotificationIds.continuationForKind(
          SessionKinds.forGame('word_sudoku'),
        ),
        NotificationIds.continuationSudoku,
      );
      expect(
        NotificationIds.continuationForKind(SessionKinds.practice),
        NotificationIds.continuationPractice,
      );
    });
  });
}
