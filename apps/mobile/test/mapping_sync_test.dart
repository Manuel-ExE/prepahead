import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
import 'package:prepahead_mobile/models/study_models.dart';

StudyQuestion mappingQuestion(
  String id, {
  String prompt = 'Original prompt',
  String? topicId = 'algebra',
  String mappingStatus = 'suggested',
  double mappingConfidence = .65,
  String? reviewedBy,
  String? reviewedAt,
}) => StudyQuestion(
  id: id,
  subjectId: 'mathematics',
  topic: 'Legacy topic',
  topicId: topicId,
  mappingStatus: mappingStatus,
  mappingConfidence: mappingConfidence,
  mappingReviewedBy: reviewedBy,
  mappingReviewedAt: reviewedAt,
  mappingReviewStatus: mappingStatus == 'verified' ? 'approved' : 'pending',
  prompt: prompt,
  options: const [
    QuestionOption(id: 'A', text: 'One'),
    QuestionOption(id: 'B', text: 'Two'),
    QuestionOption(id: 'C', text: 'Three'),
    QuestionOption(id: 'D', text: 'Four'),
  ],
  correctOptionId: 'A',
  explanation: 'Because.',
  sourceLabel: 'Test source',
);

Future<Map<String, dynamic>?> reviewMetadata(
  AppDatabase database,
  String questionId,
) async {
  final row = await (database.select(database.appSettings)
        ..where(
          (setting) =>
              setting.key.equals('question_mapping_review:$questionId'),
        ))
      .getSingleOrNull();
  return row == null ? null : jsonDecode(row.value) as Map<String, dynamic>;
}

void main() {
  test('verified mapping and reviewer metadata survive normal synchronization', () async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    try {
      final repository = StudyRepository(database);
      final verified = mappingQuestion(
        'verified',
        mappingStatus: 'verified',
        mappingConfidence: 1,
        reviewedBy: 'reviewer-17',
        reviewedAt: '2026-11-09T10:00:00Z',
      );
      await repository.syncBundledQuestions([verified]);
      await repository.syncBundledQuestions([
        mappingQuestion(
          'verified',
          mappingStatus: 'suggested',
          topicId: 'different-topic',
          reviewedBy: 'pack-importer',
          reviewedAt: '2026-11-10T10:00:00Z',
        ),
      ]);

      final row = await database.select(database.questions).getSingle();
      expect(row.mappingStatus, 'verified');
      expect(row.topicId, 'algebra');
      expect(row.mappingConfidence, 1);
      expect(await reviewMetadata(database, 'verified'), {
        'status': 'approved',
        'reviewedBy': 'reviewer-17',
        'reviewedAt': '2026-11-09T10:00:00Z',
      });
    } finally {
      await database.close();
    }
  });

  test('changed verified content is flagged without downgrading its mapping', () async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    try {
      final repository = StudyRepository(database);
      await repository.syncBundledQuestions([
        mappingQuestion(
          'changed',
          mappingStatus: 'verified',
          mappingConfidence: 1,
          reviewedBy: 'reviewer-17',
          reviewedAt: '2026-11-09T10:00:00Z',
        ),
      ]);
      await repository.syncBundledQuestions([
        mappingQuestion(
          'changed',
          prompt: 'Changed prompt',
          mappingStatus: 'unmapped',
          topicId: null,
        ),
      ]);

      final row = await database.select(database.questions).getSingle();
      expect(row.mappingStatus, 'needs_review');
      expect(row.topicId, 'algebra');
      expect((await reviewMetadata(database, 'changed'))!['status'], 'needs_review');
      expect((await reviewMetadata(database, 'changed'))!['reviewedBy'], 'reviewer-17');
    } finally {
      await database.close();
    }
  });

  test('new questions retain their initial mapping status and metadata', () async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    try {
      final repository = StudyRepository(database);
      await repository.syncBundledQuestions([
        mappingQuestion(
          'suggested',
          mappingStatus: 'suggested',
          reviewedBy: 'importer',
          reviewedAt: '2026-11-09T10:00:00Z',
        ),
        mappingQuestion(
          'ambiguous',
          topicId: null,
          mappingStatus: 'ambiguous',
        ),
        mappingQuestion(
          'unmapped',
          topicId: null,
          mappingStatus: 'unmapped',
        ),
      ]);

      final rows = await database.select(database.questions).get();
      expect({for (final row in rows) row.id: row.mappingStatus}, {
        'suggested': 'suggested',
        'ambiguous': 'ambiguous',
        'unmapped': 'unmapped',
      });
      expect((await reviewMetadata(database, 'suggested'))!['reviewedBy'], 'importer');
    } finally {
      await database.close();
    }
  });
}
