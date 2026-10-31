import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../models/study_models.dart';
import 'database.dart';

class StudyRepository {
  StudyRepository(this.database);

  final AppDatabase database;
  final Uuid _uuid = const Uuid();

  Future<void> seedQuestionsIfEmpty(List<StudyQuestion> samples) async {
    if ((await database.select(database.questions).get()).isNotEmpty) return;
    await database.batch((batch) {
      batch.insertAll(
        database.questions,
        samples.map((question) => QuestionsCompanion.insert(
              id: question.id,
              exam: const Value('JAMB_UTME'),
              subjectId: question.subjectId,
              topic: question.topic,
              prompt: question.prompt,
              optionsJson: jsonEncode(
                  question.options.map((option) => option.toJson()).toList()),
              correctOptionId: question.correctOptionId,
              explanation: question.explanation,
              sourceLabel: question.sourceLabel,
              schemaVersion: const Value(1),
            )),
        mode: InsertMode.insertOrIgnore,
      );
    });
  }

  Future<int> questionCount() async =>
      (await database.select(database.questions).get()).length;

  Future<bool> hasCompletedWelcome() async {
    final setting = await (database.select(database.appSettings)
          ..where((table) => table.key.equals('welcome_completed')))
        .getSingleOrNull();
    return setting?.value == 'true';
  }

  Future<void> completeWelcome() async {
    await database.into(database.appSettings).insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: 'welcome_completed', value: 'true'),
        );
  }

  Future<List<SubjectInfo>> availableSubjects() async {
    final rows = await (database.select(database.questions)
          ..orderBy([(table) => OrderingTerm.asc(table.subjectId)]))
        .get();
    final counts = <String, int>{};
    for (final row in rows) {
      counts.update(row.subjectId, (count) => count + 1, ifAbsent: () => 1);
    }
    return [
      for (final entry in counts.entries)
        SubjectInfo(
          id: entry.key,
          name: displaySubjectName(entry.key),
          questionCount: entry.value,
        ),
    ];
  }

  Future<SessionSnapshot?> findActiveSession() async {
    final session = await (database.select(database.studySessions)
          ..where((table) => table.status.equals('in_progress'))
          ..orderBy([(table) => OrderingTerm.desc(table.updatedAtMs)])
          ..limit(1))
        .getSingleOrNull();
    return session == null ? null : loadSession(session.id);
  }

  Future<SessionSnapshot> startSession({
    int questionLimit = 10,
    String? subjectId,
  }) async {
    final query = database.select(database.questions);
    if (subjectId != null) {
      query.where((table) => table.subjectId.equals(subjectId));
    }
    final rows = await (query
          ..orderBy([(table) => OrderingTerm.asc(table.id)])
          ..limit(questionLimit))
        .get();
    if (rows.isEmpty) {
      throw StateError('No downloaded questions are available.');
    }

    final id = _uuid.v4();
    final now = DateTime.now().millisecondsSinceEpoch;
    await database.transaction(() async {
      await database
          .into(database.studySessions)
          .insert(StudySessionsCompanion.insert(
            id: id,
            startedAtMs: now,
            updatedAtMs: now,
          ));
      await database.batch((batch) {
        batch.insertAll(
          database.sessionQuestions,
          [
            for (var index = 0; index < rows.length; index++)
              SessionQuestionsCompanion.insert(
                sessionId: id,
                questionId: rows[index].id,
                position: index,
              ),
          ],
        );
      });
    });
    return (await loadSession(id))!;
  }

  Future<SessionSnapshot?> loadSession(String sessionId) async {
    final session = await (database.select(database.studySessions)
          ..where((table) => table.id.equals(sessionId)))
        .getSingleOrNull();
    if (session == null) return null;

    final links = await (database.select(database.sessionQuestions)
          ..where((table) => table.sessionId.equals(sessionId))
          ..orderBy([(table) => OrderingTerm.asc(table.position)]))
        .get();
    final questionIds = links.map((link) => link.questionId).toList();
    final rows = questionIds.isEmpty
        ? <Question>[]
        : await (database.select(database.questions)
              ..where((table) => table.id.isIn(questionIds)))
            .get();
    final rowById = {for (final row in rows) row.id: row};
    final questions = [
      for (final link in links)
        if (rowById[link.questionId] case final row?)
          StudyQuestion.fromRow(row),
    ];
    final answerRows = await (database.select(database.sessionAnswers)
          ..where((table) => table.sessionId.equals(sessionId)))
        .get();
    return SessionSnapshot(
      id: session.id,
      questions: questions,
      currentIndex: session.currentIndex
          .clamp(0, questions.isEmpty ? 0 : questions.length - 1),
      answers: {
        for (final answer in answerRows)
          answer.questionId: answer.selectedOptionId
      },
      status: session.status,
      startedAt: DateTime.fromMillisecondsSinceEpoch(session.startedAtMs),
    );
  }

  Future<void> saveAnswer({
    required String sessionId,
    required String questionId,
    required String? optionId,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await database.into(database.sessionAnswers).insertOnConflictUpdate(
          SessionAnswersCompanion.insert(
            sessionId: sessionId,
            questionId: questionId,
            selectedOptionId: Value(optionId),
            updatedAtMs: now,
          ),
        );
    await (database.update(database.studySessions)
          ..where((table) => table.id.equals(sessionId)))
        .write(StudySessionsCompanion(updatedAtMs: Value(now)));
  }

  Future<void> updateCurrentIndex(
      {required String sessionId, required int index}) async {
    await (database.update(database.studySessions)
          ..where((table) => table.id.equals(sessionId)))
        .write(StudySessionsCompanion(
      currentIndex: Value(index),
      updatedAtMs: Value(DateTime.now().millisecondsSinceEpoch),
    ));
  }

  Future<void> completeSession(String sessionId) async {
    await (database.update(database.studySessions)
          ..where((table) => table.id.equals(sessionId)))
        .write(StudySessionsCompanion(
      status: const Value('completed'),
      updatedAtMs: Value(DateTime.now().millisecondsSinceEpoch),
    ));
  }
}
