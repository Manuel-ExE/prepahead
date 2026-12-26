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
  }) => StudyQuestion(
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

      final byEnglish = await repository.loadBookmarks(
        subjectId: 'use-of-english',
      );
      expect(byEnglish, hasLength(1));
      expect(byEnglish.first.question.id, 'b2');

      await repository.toggleBookmark('b1');
      expect(await repository.isBookmarked('b1'), isFalse);
      expect(await repository.bookmarkCount(), 1);
      expect(
        await repository.loadBookmarks(),
        everyElement(
          predicate<BookmarkEntry>((entry) => entry.question.id != 'b1'),
        ),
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

  test('loadBookmarks filters by topic', () async {
    final directory = await Directory.systemTemp.createTemp(
      'prepahead-bookmark-topic-test-',
    );
    final file = File('${directory.path}/bookmark-topic.sqlite');
    final database = AppDatabase.forTesting(NativeDatabase(file));
    try {
      final repository = StudyRepository(database);
      await repository.syncBundledQuestions([
        question(id: 'alg-1', subjectId: 'mathematics', topic: 'Algebra'),
        question(id: 'alg-2', subjectId: 'mathematics', topic: 'Algebra'),
        question(id: 'geo-1', subjectId: 'mathematics', topic: 'Geometry'),
        question(
          id: 'eng-1',
          subjectId: 'use-of-english',
          topic: 'Comprehension',
        ),
      ]);
      for (final id in ['alg-1', 'alg-2', 'geo-1', 'eng-1']) {
        await repository.toggleBookmark(id);
      }

      final algebra = await repository.loadBookmarks(topic: 'Algebra');
      expect(algebra.map((entry) => entry.question.id).toSet(), {
        'alg-1',
        'alg-2',
      });
      expect(
        algebra.every((entry) => entry.question.topic == 'Algebra'),
        isTrue,
      );

      final geometry = await repository.loadBookmarks(topic: 'Geometry');
      expect(geometry.map((entry) => entry.question.id), ['geo-1']);
    } finally {
      await database.close();
      await directory.delete(recursive: true);
    }
  });

  test('loadBookmarks composes subject and topic filters', () async {
    final directory = await Directory.systemTemp.createTemp(
      'prepahead-bookmark-compose-test-',
    );
    final file = File('${directory.path}/bookmark-compose.sqlite');
    final database = AppDatabase.forTesting(NativeDatabase(file));
    try {
      final repository = StudyRepository(database);
      await repository.syncBundledQuestions([
        question(id: 'alg-1', subjectId: 'mathematics', topic: 'Algebra'),
        question(id: 'alg-2', subjectId: 'mathematics', topic: 'Algebra'),
        question(id: 'geo-1', subjectId: 'mathematics', topic: 'Geometry'),
        question(id: 'eng-1', subjectId: 'use-of-english', topic: 'Algebra'),
      ]);
      for (final id in ['alg-1', 'alg-2', 'geo-1', 'eng-1']) {
        await repository.toggleBookmark(id);
      }

      final mathAlgebra = await repository.loadBookmarks(
        subjectId: 'mathematics',
        topic: 'Algebra',
      );
      expect(mathAlgebra.map((entry) => entry.question.id).toSet(), {
        'alg-1',
        'alg-2',
      });

      // The English bookmark shares the topic but not the subject.
      final englishAlgebra = await repository.loadBookmarks(
        subjectId: 'use-of-english',
        topic: 'Algebra',
      );
      expect(englishAlgebra.map((entry) => entry.question.id), ['eng-1']);

      final mathAll = await repository.loadBookmarks(subjectId: 'mathematics');
      expect(mathAll.map((entry) => entry.question.id).toSet(), {
        'alg-1',
        'alg-2',
        'geo-1',
      });
    } finally {
      await database.close();
      await directory.delete(recursive: true);
    }
  });

  test('bookmarkTopicIds returns distinct topics within a subject', () async {
    final directory = await Directory.systemTemp.createTemp(
      'prepahead-bookmark-topics-test-',
    );
    final file = File('${directory.path}/bookmark-topics.sqlite');
    final database = AppDatabase.forTesting(NativeDatabase(file));
    try {
      final repository = StudyRepository(database);
      await repository.syncBundledQuestions([
        question(id: 'alg-1', subjectId: 'mathematics', topic: 'Algebra'),
        question(id: 'geo-1', subjectId: 'mathematics', topic: 'Geometry'),
        question(
          id: 'eng-1',
          subjectId: 'use-of-english',
          topic: 'Comprehension',
        ),
      ]);
      for (final id in ['alg-1', 'geo-1', 'eng-1']) {
        await repository.toggleBookmark(id);
      }

      expect(await repository.bookmarkTopicIds(), [
        'Algebra',
        'Comprehension',
        'Geometry',
      ]);
      expect(await repository.bookmarkTopicIds(subjectId: 'mathematics'), [
        'Algebra',
        'Geometry',
      ]);
      expect(await repository.bookmarkTopicIds(subjectId: 'physics'), isEmpty);
    } finally {
      await database.close();
      await directory.delete(recursive: true);
    }
  });

  test(
    'practising filtered bookmarks starts a session with exactly them',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'prepahead-bookmark-practise-test-',
      );
      final file = File('${directory.path}/bookmark-practise.sqlite');
      final database = AppDatabase.forTesting(NativeDatabase(file));
      try {
        final repository = StudyRepository(database);
        await repository.syncBundledQuestions([
          question(id: 'alg-1', subjectId: 'mathematics', topic: 'Algebra'),
          question(id: 'alg-2', subjectId: 'mathematics', topic: 'Algebra'),
          question(id: 'geo-1', subjectId: 'mathematics', topic: 'Geometry'),
        ]);
        for (final id in ['alg-1', 'alg-2', 'geo-1']) {
          await repository.toggleBookmark(id);
        }

        final filtered = await repository.loadBookmarks(
          subjectId: 'mathematics',
          topic: 'Algebra',
        );
        final session = await repository.startSessionForQuestions(
          questionIds: filtered
              .map((entry) => entry.question.id)
              .toList(growable: false),
        );

        expect(session.mode, SessionMode.practice);
        expect(session.questions, hasLength(2));
        expect(session.questions.map((row) => row.id).toSet(), {
          'alg-1',
          'alg-2',
        });
        expect(
          session.questions.map((row) => row.id),
          isNot(contains('geo-1')),
        );
      } finally {
        await database.close();
        await directory.delete(recursive: true);
      }
    },
  );

  test('bookmarks and topic filters survive reopening the database', () async {
    final directory = await Directory.systemTemp.createTemp(
      'prepahead-bookmark-topic-persist-test-',
    );
    final file = File('${directory.path}/bookmark-topic-persist.sqlite');

    var database = AppDatabase.forTesting(NativeDatabase(file));
    var repository = StudyRepository(database);
    await repository.syncBundledQuestions([
      question(id: 'alg-1', subjectId: 'mathematics', topic: 'Algebra'),
      question(id: 'geo-1', subjectId: 'mathematics', topic: 'Geometry'),
    ]);
    await repository.toggleBookmark('alg-1');
    await repository.toggleBookmark('geo-1');
    await database.close();

    database = AppDatabase.forTesting(NativeDatabase(file));
    repository = StudyRepository(database);
    try {
      expect(await repository.bookmarkCount(), 2);
      final algebra = await repository.loadBookmarks(topic: 'Algebra');
      expect(algebra.map((entry) => entry.question.id), ['alg-1']);
      final mathGeometry = await repository.loadBookmarks(
        subjectId: 'mathematics',
        topic: 'Geometry',
      );
      expect(mathGeometry.map((entry) => entry.question.id), ['geo-1']);
      expect(await repository.bookmarkTopicIds(), ['Algebra', 'Geometry']);
    } finally {
      await database.close();
      await directory.delete(recursive: true);
    }
  });

  test('filtered results are empty when nothing matches', () async {
    final directory = await Directory.systemTemp.createTemp(
      'prepahead-bookmark-empty-filter-test-',
    );
    final file = File('${directory.path}/bookmark-empty-filter.sqlite');
    final database = AppDatabase.forTesting(NativeDatabase(file));
    try {
      final repository = StudyRepository(database);
      await repository.syncBundledQuestions([
        question(id: 'alg-1', subjectId: 'mathematics', topic: 'Algebra'),
        question(id: 'geo-1', subjectId: 'mathematics', topic: 'Geometry'),
      ]);
      await repository.toggleBookmark('alg-1');
      await repository.toggleBookmark('geo-1');

      expect(await repository.loadBookmarks(topic: 'Trigonometry'), isEmpty);
      expect(
        await repository.loadBookmarks(subjectId: 'use-of-english'),
        isEmpty,
      );
      expect(
        await repository.loadBookmarks(
          subjectId: 'mathematics',
          topic: 'Calculus',
        ),
        isEmpty,
      );
      expect(
        await repository.bookmarkTopicIds(subjectId: 'chemistry'),
        isEmpty,
      );
      // The unfiltered set is untouched by an empty filter result.
      expect(await repository.loadBookmarks(), hasLength(2));
    } finally {
      await database.close();
      await directory.delete(recursive: true);
    }
  });

  test(
    'a quarantined bookmark blocks bulk practise but a safe one works',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'prepahead-bookmark-quarantine-test-',
      );
      final file = File('${directory.path}/bookmark-quarantine.sqlite');
      final database = AppDatabase.forTesting(NativeDatabase(file));
      try {
        final repository = StudyRepository(database);
        // chemistry_3 is on the academic quarantine list.
        await repository.syncBundledQuestions([
          question(id: 'chemistry_3', subjectId: 'chemistry', topic: 'Organic'),
          question(id: 'safe-1', subjectId: 'chemistry', topic: 'Organic'),
        ]);
        await repository.toggleBookmark('chemistry_3');
        await repository.toggleBookmark('safe-1');

        final filtered = await repository.loadBookmarks(subjectId: 'chemistry');
        // The bookmark is still listed, but starting it in a session is refused.
        expect(filtered.map((entry) => entry.question.id).toSet(), {
          'chemistry_3',
          'safe-1',
        });
        await expectLater(
          repository.startSessionForQuestions(
            questionIds: filtered
                .map((entry) => entry.question.id)
                .toList(growable: false),
          ),
          throwsA(isA<StateError>()),
        );

        // The unflagged bookmark in the same subject still starts normally.
        final session = await repository.startSessionForQuestions(
          questionIds: ['safe-1'],
        );
        expect(session.questions.single.id, 'safe-1');
        expect(await repository.isBookmarked('chemistry_3'), isTrue);
      } finally {
        await database.close();
        await directory.delete(recursive: true);
      }
    },
  );
}
