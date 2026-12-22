import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
import 'package:prepahead_mobile/models/study_models.dart';

void main() {
  StudyQuestion question({
    required String id,
    required String subjectId,
    String topic = 'Algebra',
  }) =>
      StudyQuestion(
        id: id,
        subjectId: subjectId,
        topic: topic,
        prompt: 'What is $id?',
        options: const [
          QuestionOption(id: 'A', text: 'One'),
          QuestionOption(id: 'B', text: 'Two'),
          QuestionOption(id: 'C', text: 'Three'),
          QuestionOption(id: 'D', text: 'Four'),
        ],
        correctOptionId: 'B',
        explanation: 'Explanation for $id.',
        sourceLabel: 'Original demonstration content',
      );

  test('toggleBookmark saves and removes a question bookmark', () async {
    final directory = await Directory.systemTemp.createTemp(
      'prepahead-bookmark-test-',
    );
    final file = File('${directory.path}/bookmarks.sqlite');
    final database = AppDatabase.forTesting(NativeDatabase(file));
    try {
      final repository = StudyRepository(database);
      await repository.syncBundledQuestions([
        question(id: 'b1', subjectId: 'mathematics'),
        question(id: 'b2', subjectId: 'use-of-english'),
      ]);

      expect(await repository.isBookmarked('b1'), isFalse);
      expect(await repository.bookmarkCount(), 0);

      await repository.toggleBookmark('b1');
      expect(await repository.isBookmarked('b1'), isTrue);
      expect(await repository.bookmarkCount(), 1);

      final all = await repository.loadBookmarks();
      expect(all, hasLength(1));
      expect(all.first.question.id, 'b1');

      await repository.toggleBookmark('b2');
      expect(await repository.isBookmarked('b2'), isTrue);
      expect(await repository.bookmarkCount(), 2);

      final byMath = await repository.loadBookmarks(subjectId: 'mathematics');
      expect(byMath, hasLength(1));
      expect(byMath.first.question.id, 'b1');

      final byEnglish = await repository.loadBookmarks(subjectId: 'use-of-english');
      expect(byEnglish, hasLength(1));
      expect(byEnglish.first.question.id, 'b2');

      await repository.toggleBookmark('b1');
      expect(await repository.isBookmarked('b1'), isFalse);
      expect(await repository.bookmarkCount(), 1);
      expect(
        await repository.loadBookmarks(),
        everyElement(predicate<BookmarkEntry>((entry) => entry.question.id != 'b1')),
      );

      final subjects = await repository.bookmarkSubjectIds();
      expect(subjects, contains('use-of-english'));
      expect(subjects, isNot(contains('mathematics')));
    } finally {
      await database.close();
      await directory.delete(recursive: true);
    }
  });

  test('bookmarks are newest-first and carry creation time', () async {
    final directory = await Directory.systemTemp.createTemp(
      'prepahead-bookmark-order-test-',
    );
    final file = File('${directory.path}/bookmark-order.sqlite');
    final database = AppDatabase.forTesting(NativeDatabase(file));
    try {
      final repository = StudyRepository(database);
      await repository.syncBundledQuestions([
        question(id: 'older', subjectId: 'mathematics'),
        question(id: 'newer', subjectId: 'mathematics'),
      ]);

      await repository.toggleBookmark('older');
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await repository.toggleBookmark('newer');

      final entries = await repository.loadBookmarks();
      expect(entries, hasLength(2));
      expect(entries[0].question.id, 'newer');
      expect(entries[1].question.id, 'older');
      expect(entries[0].createdAtMs, greaterThan(entries[1].createdAtMs));
    } finally {
      await database.close();
      await directory.delete(recursive: true);
    }
  });

  test(
    'bookmarks survive reopening SQLite with a new database instance',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'prepahead-bookmark-persist-test-',
      );
      final file = File('${directory.path}/bookmark-persist.sqlite');

      var database = AppDatabase.forTesting(NativeDatabase(file));
      var repository = StudyRepository(database);
      await repository.syncBundledQuestions([
        question(id: 'persist-q', subjectId: 'chemistry'),
      ]);
      await repository.toggleBookmark('persist-q');
      await database.close();

      database = AppDatabase.forTesting(NativeDatabase(file));
      repository = StudyRepository(database);
      try {
        expect(await repository.isBookmarked('persist-q'), isTrue);
        final entries = await repository.loadBookmarks();
        expect(entries, hasLength(1));
        expect(entries.first.question.id, 'persist-q');
        expect(entries.first.question.subjectId, 'chemistry');
      } finally {
        await database.close();
        await directory.delete(recursive: true);
      }
    },
  );

  test('startSessionForQuestions reopens one saved question', () async {
    final directory = await Directory.systemTemp.createTemp(
      'prepahead-bookmark-reopen-test-',
    );
    final file = File('${directory.path}/bookmark-reopen.sqlite');
    final database = AppDatabase.forTesting(NativeDatabase(file));
    try {
      final repository = StudyRepository(database);
      await repository.syncBundledQuestions([
        question(id: 'reopen-q', subjectId: 'physics'),
      ]);
      await repository.toggleBookmark('reopen-q');

      final session = await repository.startSessionForQuestions(
        questionIds: ['reopen-q'],
      );
      expect(session.questions, hasLength(1));
      expect(session.questions.first.id, 'reopen-q');
      expect(session.mode, SessionMode.practice);
      expect(session.currentIndex, 0);

      final active = await repository.findActiveSession();
      expect(active, isNotNull);
      expect(active!.id, session.id);
    } finally {
      await database.close();
      await directory.delete(recursive: true);
    }
  });
}
