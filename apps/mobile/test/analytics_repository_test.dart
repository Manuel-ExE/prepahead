import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/analytics_repository.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
import 'package:prepahead_mobile/models/study_models.dart';

const _question = StudyQuestion(
  id: 'trend-q1',
  subjectId: 'mathematics',
  topic: 'Algebra',
  prompt: 'What is 1 + 1?',
  options: [
    QuestionOption(id: 'A', text: '1'),
    QuestionOption(id: 'B', text: '2'),
  ],
  correctOptionId: 'B',
  explanation: 'Adding one and one gives two.',
  sourceLabel: 'Original demonstration content',
);

void main() {
  test(
    'weekly trend uses Monday-Sunday buckets and daily activity is recent',
    () async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(database.close);
      final studyRepository = StudyRepository(database);
      final analytics = AnalyticsRepository(database, studyRepository);
      await studyRepository.syncBundledQuestions([_question]);

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final currentMonday = today.subtract(Duration(days: today.weekday - 1));
      final previousMonday = currentMonday.subtract(const Duration(days: 7));
      final activityTimes = [
        previousMonday.add(const Duration(hours: 9)),
        previousMonday.add(const Duration(days: 3, hours: 9)),
        today.subtract(const Duration(days: 60)).add(const Duration(hours: 9)),
      ];

      for (final activityTime in activityTimes) {
        final session = await studyRepository.startSession(questionLimit: 1);
        await studyRepository.saveAnswer(
          sessionId: session.id,
          questionId: _question.id,
          optionId: 'B',
        );
        await studyRepository.completeSession(session.id);
        await database.customStatement(
          'UPDATE session_answers SET updated_at_ms = ? WHERE session_id = ?',
          [activityTime.millisecondsSinceEpoch, session.id],
        );
      }

      final summary = await analytics.loadAnalyticsSummary();
      final previousWeek = summary.weeklyTrend.singleWhere(
        (week) => week.weekStart == previousMonday,
      );

      expect(previousWeek.attempted, 2);
      expect(summary.dailyAttempted, hasLength(14));
      expect(
        summary.dailyAttempted,
        isNot(contains(_dateKey(activityTimes.last))),
      );
    },
  );
}

String _dateKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';
