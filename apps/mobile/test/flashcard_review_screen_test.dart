import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/content_safety.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
import 'package:prepahead_mobile/data/study_tools_repository.dart';
import 'package:prepahead_mobile/features/flashcard_review_screen.dart';
import 'package:prepahead_mobile/models/spaced_repetition.dart';
import 'package:prepahead_mobile/models/study_models.dart';

StudyQuestion _question({
  required String id,
  required String subjectId,
  String topic = 'Algebra',
}) => StudyQuestion(
  id: id,
  subjectId: subjectId,
  topic: topic,
  prompt: 'Prompt $id',
  options: const [
    QuestionOption(id: 'A', text: 'One'),
    QuestionOption(id: 'B', text: 'Two'),
    QuestionOption(id: 'C', text: 'Three'),
    QuestionOption(id: 'D', text: 'Four'),
  ],
  correctOptionId: 'B',
  explanation: 'Explanation for question.',
  sourceLabel: 'PrepAhead test fixture',
);

int _now() => DateTime.now().millisecondsSinceEpoch;

const _flashcardsKey = 'study_tools_flashcards_v1';

/// A roomy logical surface so the rating row and filter chips never overflow.
void _useLargeSurface(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _pumpReview(
  WidgetTester tester,
  StudyToolsRepository tools,
) async {
  await tester.pumpWidget(
    MaterialApp(home: FlashcardReviewScreen(tools: tools)),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('reveal exposes the ratings and Good reschedules the card', (
    tester,
  ) async {
    _useLargeSurface(tester);
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    final now = _now();
    await StudyRepository(
      database,
    ).syncBundledQuestions([_question(id: 'math-1', subjectId: 'mathematics')]);
    final tools = StudyToolsRepository(database);
    await tools.addFlashcard('math-1', nowMs: now);

    await _pumpReview(tester, tools);

    // The prompt shows and the answer is still hidden.
    expect(find.text('Prompt math-1', findRichText: true), findsOneWidget);
    expect(find.text('1 due'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Show answer'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Good'), findsNothing);

    await tester.tap(find.widgetWithText(FilledButton, 'Show answer'));
    await tester.pumpAndSettle();

    // Reveal shows the answer key, explanation and every rating.
    expect(find.text('Explanation for question.'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Again'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Hard'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Good'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Easy'), findsOneWidget);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Good'));
    await tester.pumpAndSettle();

    // Good schedules the next review a day out, so the card leaves the queue.
    expect(await tools.loadDueFlashcards(nowMs: now), isEmpty);
    expect(
      await tools.loadDueFlashcards(
        nowMs: now + const Duration(days: 1, minutes: 5).inMilliseconds,
      ),
      hasLength(1),
    );
    expect(find.text('No flashcards due'), findsOneWidget);
  });

  testWidgets('subject and topic filters compose on the review screen', (
    tester,
  ) async {
    _useLargeSurface(tester);
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    final now = _now();
    await StudyRepository(database).syncBundledQuestions([
      _question(id: 'math-alg', subjectId: 'mathematics', topic: 'Algebra'),
      _question(id: 'math-geo', subjectId: 'mathematics', topic: 'Geometry'),
      _question(id: 'phys-force', subjectId: 'physics', topic: 'Force'),
    ]);
    final tools = StudyToolsRepository(database);
    for (final id in ['math-alg', 'math-geo', 'phys-force']) {
      await tools.addFlashcard(id, nowMs: now);
    }

    await _pumpReview(tester, tools);
    expect(find.text('3 due'), findsOneWidget);

    // Subject filter narrows to mathematics only.
    await tester.tap(find.widgetWithText(FilterChip, 'Mathematics'));
    await tester.pumpAndSettle();
    expect(find.text('2 due'), findsOneWidget);
    // Topic chips are scoped to the selected subject.
    expect(find.widgetWithText(FilterChip, 'Algebra'), findsOneWidget);
    expect(find.widgetWithText(FilterChip, 'Geometry'), findsOneWidget);
    expect(find.widgetWithText(FilterChip, 'Force'), findsNothing);

    // Adding a topic narrows to the single composed match.
    await tester.tap(find.widgetWithText(FilterChip, 'Algebra'));
    await tester.pumpAndSettle();
    expect(find.text('1 due'), findsOneWidget);
    expect(find.text('Prompt math-alg', findRichText: true), findsOneWidget);

    // Clearing restores every due card.
    await tester.tap(find.widgetWithText(OutlinedButton, 'Clear'));
    await tester.pumpAndSettle();
    expect(find.text('3 due'), findsOneWidget);
  });

  testWidgets('an empty deck shows the first-run empty state', (tester) async {
    _useLargeSurface(tester);
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    await StudyRepository(
      database,
    ).syncBundledQuestions([_question(id: 'math-1', subjectId: 'mathematics')]);
    final tools = StudyToolsRepository(database);

    await _pumpReview(tester, tools);

    expect(find.text('No flashcards yet'), findsOneWidget);
    expect(
      find.widgetWithText(FilledButton, 'Generate flashcards'),
      findsOneWidget,
    );
  });

  testWidgets('a populated deck with nothing due shows the caught-up state', (
    tester,
  ) async {
    _useLargeSurface(tester);
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    final now = _now();
    await StudyRepository(
      database,
    ).syncBundledQuestions([_question(id: 'math-1', subjectId: 'mathematics')]);
    final tools = StudyToolsRepository(database);
    await tools.addFlashcard('math-1', nowMs: now);
    // Rating pushes the only card out to tomorrow.
    await tools.rateFlashcard('math-1', RecallRating.good, nowMs: now);

    await _pumpReview(tester, tools);

    expect(find.text('No flashcards due'), findsOneWidget);
    // The deck still has a card, so refining by subject is offered.
    expect(find.widgetWithText(FilterChip, 'Mathematics'), findsOneWidget);
  });

  testWidgets('a filter with no due cards shows a recoverable empty state', (
    tester,
  ) async {
    _useLargeSurface(tester);
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    final now = _now();
    await StudyRepository(database).syncBundledQuestions([
      _question(id: 'math-1', subjectId: 'mathematics', topic: 'Algebra'),
      _question(id: 'phys-1', subjectId: 'physics', topic: 'Force'),
    ]);
    final tools = StudyToolsRepository(database);
    await tools.addFlashcard('math-1', nowMs: now);
    await tools.addFlashcard('phys-1', nowMs: now);
    // Physics has a card, but it is not due yet.
    await tools.rateFlashcard('phys-1', RecallRating.good, nowMs: now);

    await _pumpReview(tester, tools);
    expect(find.text('1 due'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilterChip, 'Physics'));
    await tester.pumpAndSettle();

    expect(find.text('No cards match this filter'), findsOneWidget);
    expect(find.text('No flashcards due'), findsNothing);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Clear filters'));
    await tester.pumpAndSettle();
    expect(find.text('1 due'), findsOneWidget);
  });

  testWidgets('quarantined cards never enter the due queue or counts', (
    tester,
  ) async {
    _useLargeSurface(tester);
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    final now = _now();
    final blockedId = questionReviewFlags.first.questionId;
    await StudyRepository(
      database,
    ).syncBundledQuestions([_question(id: 'safe-1', subjectId: 'mathematics')]);
    final tools = StudyToolsRepository(database);
    await tools.addFlashcard('safe-1', nowMs: now);

    // Seed a due schedule for a quarantined question directly, as if it had
    // been scheduled before the question was quarantined.
    final schedule = SpacedRepetitionSchedule.newCard(nowMs: now).toJson();
    await database
        .into(database.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: _flashcardsKey,
            value: jsonEncode({
              'safe-1': SpacedRepetitionSchedule.newCard(nowMs: now).toJson(),
              blockedId: schedule,
            }),
          ),
        );

    await _pumpReview(tester, tools);

    // Only the safe card is due; the quarantined schedule is preserved but
    // withheld from the queue and the validated count.
    expect(find.text('1 due'), findsOneWidget);
    expect(find.text('2 due'), findsNothing);
    expect(await tools.flashcardCount(), 1);
    expect(await tools.hasFlashcard(blockedId), isTrue);
  });

  testWidgets('a rating made in the screen persists after reopening the '
      'database', (tester) async {
    _useLargeSurface(tester);
    final directory = Directory.systemTemp.createTempSync(
      'prepahead-flashcard-widget-',
    );
    final file = File('${directory.path}/flashcards.sqlite');
    final now = _now();
    try {
      var database = AppDatabase.forTesting(NativeDatabase(file));
      await StudyRepository(database).syncBundledQuestions([
        _question(id: 'math-1', subjectId: 'mathematics'),
      ]);
      var tools = StudyToolsRepository(database);
      await tools.addFlashcard('math-1', nowMs: now);

      await _pumpReview(tester, tools);
      await tester.tap(find.widgetWithText(FilledButton, 'Show answer'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, 'Good'));
      await tester.pumpAndSettle();
      await database.close();

      // Reopen the same file with a brand new database instance.
      database = AppDatabase.forTesting(NativeDatabase(file));
      tools = StudyToolsRepository(database);
      try {
        final cards = await tools.loadAllFlashcards();
        expect(cards, hasLength(1));
        expect(cards.single.question.id, 'math-1');
        expect(cards.single.schedule.intervalDays, 1);
        expect(await tools.loadDueFlashcards(nowMs: now), isEmpty);
      } finally {
        await database.close();
      }
    } finally {
      directory.deleteSync(recursive: true);
    }
  });
}
