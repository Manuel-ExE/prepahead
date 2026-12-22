import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/models/spaced_repetition.dart';

void main() {
  group('SpacedRepetitionSchedule', () {
    const dayMs = 86400000;
    const now = 1000000;

    test('new cards are due immediately', () {
      final card = SpacedRepetitionSchedule.newCard(nowMs: now);
      expect(card.isDue(nowMs: now), isTrue);
      expect(card.intervalDays, 0);
    });

    test('Good schedules the first and second successful reviews', () {
      final first = SpacedRepetitionSchedule.newCard(
        nowMs: now,
      ).review(RecallRating.good, nowMs: now);
      expect(first.intervalDays, 1);
      expect(first.dueAtMs, now + dayMs);

      final second = first.review(RecallRating.good, nowMs: first.dueAtMs);
      expect(second.intervalDays, 3);
    });

    test('Again resets repetition count and lowers ease', () {
      final reviewed = SpacedRepetitionSchedule.newCard(nowMs: now)
          .review(RecallRating.easy, nowMs: now)
          .review(RecallRating.again, nowMs: now + dayMs);
      expect(reviewed.repetitions, 0);
      expect(reviewed.intervalDays, 1);
      expect(
        reviewed.dueAtMs,
        now + dayMs + const Duration(minutes: 10).inMilliseconds,
      );
      expect(reviewed.easeFactor, lessThan(2.5));
    });

    test('Hard lowers ease and spaces the next review', () {
      final card = SpacedRepetitionSchedule.newCard(
        nowMs: now,
      ).review(RecallRating.hard, nowMs: now);
      expect(card.intervalDays, 1);
      expect(card.easeFactor, lessThan(2.5));
    });

    test('Easy increases ease and spaces the next review further', () {
      final card = SpacedRepetitionSchedule.newCard(
        nowMs: now,
      ).review(RecallRating.easy, nowMs: now);
      expect(card.intervalDays, 4);
      expect(card.easeFactor, greaterThan(2.5));
    });

    test('intervals are capped at ninety days', () {
      final longInterval = const SpacedRepetitionSchedule(
        dueAtMs: now,
        intervalDays: 89,
        easeFactor: 3.0,
        repetitions: 20,
        reviewedAtMs: now,
      ).review(RecallRating.easy, nowMs: now);
      expect(longInterval.intervalDays, 90);
    });

    test('schedule survives JSON round-trip', () {
      final card = SpacedRepetitionSchedule.newCard(
        nowMs: now,
      ).review(RecallRating.hard, nowMs: now);
      final restored = SpacedRepetitionSchedule.fromJson(card.toJson());
      expect(restored.toJson(), card.toJson());
    });
  });
}
