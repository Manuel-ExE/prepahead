import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prepahead_mobile/data/database.dart';
import 'package:prepahead_mobile/data/pomodoro_repository.dart';
import 'package:prepahead_mobile/data/study_dashboard_repository.dart';
import 'package:prepahead_mobile/data/study_repository.dart';
import 'package:prepahead_mobile/models/pomodoro.dart';
import 'package:prepahead_mobile/models/study_models.dart';

StudyQuestion _question(
  String id, {
  String subjectId = 'mathematics',
  String topic = 'Algebra',
}) => StudyQuestion(
  id: id,
  subjectId: subjectId,
  topic: topic,
  prompt: 'What is 1 + 1?',
  options: const [
    QuestionOption(id: 'A', text: '1'),
    QuestionOption(id: 'B', text: '2'),
    QuestionOption(id: 'C', text: '3'),
    QuestionOption(id: 'D', text: '4'),
  ],
  correctOptionId: 'B',
  explanation: 'Adding one and one gives two.',
  sourceLabel: 'Original demonstration content',
);

const _custom = PomodoroConfig(
  focusMinutes: 30,
  shortBreakMinutes: 6,
  longBreakMinutes: 20,
  cyclesBeforeLongBreak: 3,
);

PomodoroTimerState _focusState({
  required PomodoroConfig config,
  int cyclesCompleted = 0,
  int runningSinceMs = 0,
}) => PomodoroTimerState(
  sessionId: 's',
  config: config,
  stage: PomodoroStage.focus,
  cyclesCompleted: cyclesCompleted,
  remainingMs: config.focusMs,
  awaitingStart: false,
  runningSinceMs: runningSinceMs,
  startedAtMs: 0,
);

void main() {
  group('PomodoroConfig', () {
    test('presets keep the shipped short and long rhythms', () {
      expect(PomodoroConfig.shortStudy.focusMinutes, 25);
      expect(PomodoroConfig.shortStudy.shortBreakMinutes, 5);
      expect(PomodoroConfig.shortStudy.longBreakMinutes, 15);
      expect(PomodoroConfig.shortStudy.cyclesBeforeLongBreak, 4);
      expect(PomodoroConfig.longStudy.focusMinutes, 50);
      expect(PomodoroConfig.longStudy.shortBreakMinutes, 10);
      expect(PomodoroConfig.longStudy.longBreakMinutes, 25);
      expect(PomodoroConfig.longStudy.cyclesBeforeLongBreak, 3);
    });

    test('normalised clamps every field into a supported range', () {
      final wild =
          const PomodoroConfig(
            focusMinutes: 1,
            shortBreakMinutes: 0,
            longBreakMinutes: 999,
            cyclesBeforeLongBreak: 99,
          ).normalized();
      expect(wild.focusMinutes, PomodoroConfig.minFocusMinutes);
      expect(wild.shortBreakMinutes, PomodoroConfig.minBreakMinutes);
      expect(wild.longBreakMinutes, PomodoroConfig.maxBreakMinutes);
      expect(
        wild.cyclesBeforeLongBreak,
        PomodoroConfig.maxCyclesBeforeLongBreak,
      );

      final high =
          const PomodoroConfig(
            focusMinutes: 999,
            shortBreakMinutes: 999,
            longBreakMinutes: 0,
            cyclesBeforeLongBreak: 1,
          ).normalized();
      expect(high.focusMinutes, PomodoroConfig.maxFocusMinutes);
      expect(high.shortBreakMinutes, PomodoroConfig.maxBreakMinutes);
      expect(high.longBreakMinutes, PomodoroConfig.minBreakMinutes);
      expect(
        high.cyclesBeforeLongBreak,
        PomodoroConfig.minCyclesBeforeLongBreak,
      );
    });

    test('json round-trip is stable and repairs bad payloads', () {
      final decoded = PomodoroConfig.fromJson(_custom.toJson());
      expect(decoded.focusMinutes, _custom.focusMinutes);
      expect(decoded.shortBreakMinutes, _custom.shortBreakMinutes);
      expect(decoded.longBreakMinutes, _custom.longBreakMinutes);
      expect(decoded.cyclesBeforeLongBreak, _custom.cyclesBeforeLongBreak);

      final repaired = PomodoroConfig.fromJson(const {'focusMinutes': -5});
      expect(repaired.focusMinutes, PomodoroConfig.minFocusMinutes);
      expect(
        repaired.shortBreakMinutes,
        PomodoroConfig.shortStudy.shortBreakMinutes,
      );
    });

    test('seconds getters and launch subject normalisation', () {
      expect(_custom.focusSeconds, 30 * 60);
      expect(_custom.focusMs, 30 * 60 * 1000);
      expect(_custom.shortBreakSeconds, 6 * 60);
      expect(_custom.longBreakSeconds, 20 * 60);

      const empty = PomodoroLaunch(config: _custom, subjectIds: <String>[]);
      expect(empty.normalizedSubjectIds, isNull);
      const some = PomodoroLaunch(config: _custom, subjectIds: ['physics']);
      expect(some.normalizedSubjectIds, ['physics']);
      const none = PomodoroLaunch(config: _custom);
      expect(none.normalizedSubjectIds, isNull);
      expect(none.questionLimit, 10);
    });
  });

  group('PomodoroTimerState', () {
    test('start begins a running focus block', () {
      final started = _focusState(config: _custom).startedAt(1000);
      expect(started.isRunning, isTrue);
      expect(started.stage, PomodoroStage.focus);
      expect(started.cyclesCompleted, 0);
      expect(started.remainingAt(1000), _custom.focusMs);
    });

    test('remaining time is derived from the wall clock, not ticks', () {
      final started = _focusState(config: _custom).startedAt(1000);
      expect(started.remainingAt(1000 + 60000), _custom.focusMs - 60000);
      // A single large jump (backgrounded app) is measured the same way.
      expect(started.remainingAt(1000 + _custom.focusMs + 1), 0);
      expect(started.isExpiredAt(1000 + _custom.focusMs), isTrue);
    });

    test('a paused timer never keeps counting and resumes correctly', () {
      final started = _focusState(config: _custom).startedAt(1000);
      final paused = started.pausedAt(1000 + 60000);
      expect(paused.isRunning, isFalse);
      final frozen = paused.remainingMs;
      expect(frozen, _custom.focusMs - 60000);
      // Time passes, but a paused timer stays frozen.
      expect(paused.remainingAt(1000 + 600000), frozen);
      expect(paused.isExpiredAt(1000 + 6000000), isFalse);

      final resumed = paused.resumedAt(1000 + 600000);
      expect(resumed.isRunning, isTrue);
      expect(resumed.remainingAt(1000 + 600000), frozen);
      expect(resumed.remainingAt(1000 + 601000), frozen - 1000);
    });

    test('reset restarts the focus block and clears banked cycles', () {
      final started = _focusState(config: _custom, cyclesCompleted: 3);
      final reset = started.resetAt(5000);
      expect(reset.stage, PomodoroStage.focus);
      expect(reset.cyclesCompleted, 0);
      expect(reset.isRunning, isTrue);
      expect(reset.remainingMs, _custom.focusMs);
    });

    test(
      'a completed focus block credits focus time and waits at the break',
      () {
        final started = _focusState(config: _custom).startedAt(0);
        final advance = started.advanceAfterExpiry(_custom.focusMs);
        expect(advance.completed, PomodoroStage.focus);
        expect(advance.creditedFocusMs, _custom.focusMs);
        expect(advance.state.stage, PomodoroStage.shortBreak);
        expect(advance.state.cyclesCompleted, 1);
        // The next phase waits for the student instead of auto-starting.
        expect(advance.state.awaitingStart, isTrue);
        expect(advance.state.isRunning, isFalse);
        expect(advance.state.remainingMs, _custom.shortBreakSeconds * 1000);
      },
    );

    test('a completed break credits nothing and returns to focus', () {
      final onBreak = PomodoroTimerState(
        sessionId: 's',
        config: _custom,
        stage: PomodoroStage.shortBreak,
        cyclesCompleted: 1,
        remainingMs: _custom.shortBreakSeconds * 1000,
        awaitingStart: false,
        runningSinceMs: 0,
        startedAtMs: 0,
      );
      final advance = onBreak.advanceAfterExpiry(
        _custom.shortBreakSeconds * 1000,
      );
      expect(advance.completed, PomodoroStage.shortBreak);
      expect(advance.creditedFocusMs, 0);
      expect(advance.state.stage, PomodoroStage.focus);
      expect(advance.state.cyclesCompleted, 1);
    });

    test(
      'a long break is scheduled every configured number of focus blocks',
      () {
        const config = PomodoroConfig(
          focusMinutes: 25,
          shortBreakMinutes: 5,
          longBreakMinutes: 15,
          cyclesBeforeLongBreak: 2,
        );
        var state = _focusState(config: config);
        final first = state.advanceAfterExpiry(config.focusMs);
        expect(first.state.stage, PomodoroStage.shortBreak);
        expect(first.state.cyclesCompleted, 1);

        state = first.state.skipToFocusAt(config.focusMs + 1);
        final second = state.advanceAfterExpiry(config.focusMs * 2);
        expect(second.state.stage, PomodoroStage.longBreak);
        expect(second.state.cyclesCompleted, 2);
        expect(second.state.remainingMs, config.longBreakSeconds * 1000);
      },
    );

    test('skip returns straight to a running focus block', () {
      final onBreak = PomodoroTimerState(
        sessionId: 's',
        config: _custom,
        stage: PomodoroStage.longBreak,
        cyclesCompleted: 3,
        remainingMs: _custom.longBreakSeconds * 1000,
        awaitingStart: true,
        startedAtMs: 0,
      );
      final skipped = onBreak.skipToFocusAt(7000);
      expect(skipped.stage, PomodoroStage.focus);
      expect(skipped.isRunning, isTrue);
      expect(skipped.cyclesCompleted, 3);
      expect(skipped.remainingAt(7000), _custom.focusMs);
    });

    test('timer state json round-trips', () {
      final started = _focusState(
        config: _custom,
        cyclesCompleted: 2,
      ).startedAt(1234);
      final restored = PomodoroTimerState.fromJson(started.toJson());
      expect(restored.sessionId, started.sessionId);
      expect(restored.stage, started.stage);
      expect(restored.cyclesCompleted, started.cyclesCompleted);
      expect(restored.remainingMs, started.remainingMs);
      expect(restored.runningSinceMs, started.runningSinceMs);
      expect(restored.config.focusMinutes, _custom.focusMinutes);
    });
  });

  group('PomodoroRepository', () {
    test('start, pause, resume and reset persist across calls', () async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      try {
        final repository = PomodoroRepository(database);
        await repository.start(sessionId: 's1', config: _custom, nowMs: 0);
        var timer = (await repository.loadTimerFor('s1'))!;
        expect(timer.isRunning, isTrue);
        expect(timer.stage, PomodoroStage.focus);

        timer = await repository.pause(nowMs: 60000);
        expect(timer.isRunning, isFalse);
        expect(timer.remainingMs, _custom.focusMs - 60000);
        expect((await repository.loadTimerFor('s1'))!.isRunning, isFalse);

        timer = await repository.resume(nowMs: 120000);
        expect(timer.isRunning, isTrue);
        expect(timer.stage, PomodoroStage.focus);

        timer = await repository.reset(nowMs: 200000);
        expect(timer.stage, PomodoroStage.focus);
        expect(timer.cyclesCompleted, 0);
        expect(timer.remainingMs, _custom.focusMs);
      } finally {
        await database.close();
      }
    });

    test(
      'sync completes an expired focus block once and credits focus',
      () async {
        final database = AppDatabase.forTesting(NativeDatabase.memory());
        try {
          final repository = PomodoroRepository(database);
          const config = PomodoroConfig(
            focusMinutes: 5,
            shortBreakMinutes: 1,
            longBreakMinutes: 2,
            cyclesBeforeLongBreak: 4,
          );
          await repository.start(sessionId: 's1', config: config, nowMs: 0);

          final expiry = config.focusMs + 1;
          final result = await repository.sync(nowMs: expiry);
          expect(result.justCompleted, PomodoroStage.focus);
          expect(result.creditedFocusMs, config.focusMs);
          expect(result.completedFocus, isTrue);
          expect(result.state!.stage, PomodoroStage.shortBreak);
          expect(result.state!.awaitingStart, isTrue);
          expect(await repository.todayFocusSeconds(nowMs: expiry), 5 * 60);

          // Duplicate completion and XP are prevented: the follow-up stage is
          // paused, so a second reconcile is a no-op and never credits again.
          final again = await repository.sync(nowMs: expiry + 60000);
          expect(again.justCompleted, isNull);
          expect(again.creditedFocusMs, 0);
          expect(await repository.todayFocusSeconds(nowMs: expiry), 5 * 60);
        } finally {
          await database.close();
        }
      },
    );

    test('a paused timer is never completed by a later sync', () async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      try {
        final repository = PomodoroRepository(database);
        await repository.start(sessionId: 's1', config: _custom, nowMs: 0);
        await repository.pause(nowMs: 1000);

        final result = await repository.sync(nowMs: _custom.focusMs * 10);
        expect(result.justCompleted, isNull);
        expect(await repository.todayFocusSeconds(nowMs: 0), 0);
      } finally {
        await database.close();
      }
    });

    test('breaks never add to the daily focus total', () async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      try {
        final repository = PomodoroRepository(database);
        const config = PomodoroConfig(
          focusMinutes: 5,
          shortBreakMinutes: 1,
          longBreakMinutes: 2,
          cyclesBeforeLongBreak: 4,
        );
        await repository.start(sessionId: 's1', config: config, nowMs: 0);
        await repository.sync(nowMs: config.focusMs + 1);
        // On a break now; start it, then let it expire.
        await repository.resume(nowMs: config.focusMs + 1);
        final breakResult = await repository.sync(
          nowMs: config.focusMs + config.shortBreakSeconds * 1000 + 2,
        );
        expect(breakResult.justCompleted, PomodoroStage.shortBreak);
        expect(breakResult.creditedFocusMs, 0);
        expect(
          await repository.todayFocusSeconds(nowMs: config.focusMs + 1),
          5 * 60,
        );
      } finally {
        await database.close();
      }
    });

    test(
      'summary reports focused time only and buckets by local day',
      () async {
        final database = AppDatabase.forTesting(NativeDatabase.memory());
        try {
          final repository = PomodoroRepository(database);
          const config = PomodoroConfig(
            focusMinutes: 5,
            shortBreakMinutes: 1,
            longBreakMinutes: 2,
            cyclesBeforeLongBreak: 4,
          );
          final base = DateTime(2026, 12, 20, 9).millisecondsSinceEpoch;
          await repository.start(sessionId: 's1', config: config, nowMs: base);
          await repository.sync(nowMs: base + config.focusMs + 1);

          final summary = await repository.summary(nowMs: base);
          expect(summary.todaySeconds, 5 * 60);
          expect(summary.windowSeconds, 5 * 60);
          expect(summary.hasHistory, isTrue);
          expect(summary.days, hasLength(7));
          expect(summary.days.last.dateKey, pomodoroDateKey(base));
          expect(pomodoroDateKey(base), '2026-12-20');
        } finally {
          await database.close();
        }
      },
    );

    test('config persists and is the default when nothing is saved', () async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      try {
        final repository = PomodoroRepository(database);
        expect(
          (await repository.loadConfig()).focusMinutes,
          PomodoroConfig.shortStudy.focusMinutes,
        );
        await repository.saveConfig(_custom);
        final loaded = await repository.loadConfig();
        expect(loaded.focusMinutes, _custom.focusMinutes);
        expect(loaded.shortBreakMinutes, _custom.shortBreakMinutes);
        expect(loaded.longBreakMinutes, _custom.longBreakMinutes);
        expect(loaded.cyclesBeforeLongBreak, _custom.cyclesBeforeLongBreak);
      } finally {
        await database.close();
      }
    });
  });

  group('Pomodoro practice sessions', () {
    test('a custom rhythm is stored on the practice session', () async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      try {
        final repository = StudyRepository(database);
        await repository.syncBundledQuestions([
          _question('q1'),
          _question('q2'),
        ]);
        final session = await repository.startSession(
          questionLimit: 2,
          pomodoroConfig: _custom,
        );
        expect(session.hasPomodoro, isTrue);
        expect(session.pomodoroPhase, PomodoroPhase.focus);
        expect(session.pomodoroFocusSeconds, _custom.focusSeconds);
        expect(session.pomodoroBreakSeconds, _custom.shortBreakSeconds);
        expect(session.pomodoroCyclesCompleted, 0);
        expect(
          session.deadlineAt!.difference(session.startedAt),
          const Duration(minutes: 30),
        );
      } finally {
        await database.close();
      }
    });

    test('multi-subject selection draws from every chosen subject', () async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      try {
        final repository = StudyRepository(database);
        await repository.syncBundledQuestions([
          _question('m1'),
          _question('m2'),
          _question('m3'),
          _question('p1', subjectId: 'physics'),
          _question('p2', subjectId: 'physics'),
          _question('p3', subjectId: 'physics'),
          _question('c1', subjectId: 'chemistry'),
        ]);
        final session = await repository.startSession(
          questionLimit: 6,
          subjectIds: ['mathematics', 'physics'],
          pomodoroConfig: _custom,
        );
        expect(session.questions, hasLength(6));
        final subjects = session.questions.map((q) => q.subjectId).toSet();
        expect(subjects, {'mathematics', 'physics'});
      } finally {
        await database.close();
      }
    });

    test('single-subject selection stays within the subject', () async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      try {
        final repository = StudyRepository(database);
        await repository.syncBundledQuestions([
          _question('m1'),
          _question('m2'),
          _question('p1', subjectId: 'physics'),
          _question('p2', subjectId: 'physics'),
        ]);
        final session = await repository.startSession(
          subjectId: 'physics',
          questionLimit: 5,
          pomodoroConfig: _custom,
        );
        expect(session.questions, hasLength(2));
        expect(
          session.questions.every((q) => q.subjectId == 'physics'),
          isTrue,
        );
      } finally {
        await database.close();
      }
    });

    test('pomodoro rhythms are rejected for timed mocks', () async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      try {
        final repository = StudyRepository(database);
        await repository.syncBundledQuestions([_question('q1')]);
        await expectLater(
          repository.startSession(
            questionLimit: 1,
            mode: SessionMode.timedMock,
            timeLimit: const Duration(minutes: 10),
            pomodoroConfig: _custom,
          ),
          throwsA(isA<ArgumentError>()),
        );
      } finally {
        await database.close();
      }
    });

    test('a single subject and subject list cannot be combined', () async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      try {
        final repository = StudyRepository(database);
        await expectLater(
          repository.startSession(
            subjectId: 'mathematics',
            subjectIds: ['physics'],
          ),
          throwsA(isA<ArgumentError>()),
        );
      } finally {
        await database.close();
      }
    });
  });

  group('Pomodoro persistence and recovery', () {
    test(
      'a paused timer survives closing and reopening the database',
      () async {
        final directory = await Directory.systemTemp.createTemp(
          'prepahead-pomo-',
        );
        final file = File('${directory.path}/pomodoro.sqlite');
        var database = AppDatabase.forTesting(NativeDatabase(file));
        final base = DateTime.now().millisecondsSinceEpoch;
        try {
          var repository = PomodoroRepository(database);
          await repository.start(sessionId: 's1', config: _custom, nowMs: base);
          await repository.pause(nowMs: base + 60000);
          await database.close();

          database = AppDatabase.forTesting(NativeDatabase(file));
          repository = PomodoroRepository(database);
          final recovered = (await repository.loadTimerFor('s1'))!;
          expect(recovered.isRunning, isFalse);
          expect(recovered.stage, PomodoroStage.focus);
          expect(recovered.remainingMs, _custom.focusMs - 60000);
          expect(recovered.config.focusMinutes, _custom.focusMinutes);
        } finally {
          await database.close();
          await directory.delete(recursive: true);
        }
      },
    );

    test('an expired timer completes exactly once after reopening', () async {
      final directory = await Directory.systemTemp.createTemp(
        'prepahead-pomo-',
      );
      final file = File('${directory.path}/expired.sqlite');
      var database = AppDatabase.forTesting(NativeDatabase(file));
      const config = PomodoroConfig(
        focusMinutes: 5,
        shortBreakMinutes: 1,
        longBreakMinutes: 2,
        cyclesBeforeLongBreak: 4,
      );
      final base = DateTime.now().millisecondsSinceEpoch - 10 * 60 * 1000;
      try {
        var repository = PomodoroRepository(database);
        await repository.start(sessionId: 's1', config: config, nowMs: base);
        await database.close();

        database = AppDatabase.forTesting(NativeDatabase(file));
        repository = PomodoroRepository(database);
        final result = await repository.sync();
        expect(result.justCompleted, PomodoroStage.focus);
        expect(result.creditedFocusMs, config.focusMs);

        final again = await repository.sync();
        expect(again.justCompleted, isNull);
        expect(await repository.todayFocusSeconds(), 5 * 60);
      } finally {
        await database.close();
        await directory.delete(recursive: true);
      }
    });
  });

  group('XP, streak and dashboard compatibility', () {
    test(
      'completing a pomodoro session keeps XP and streak semantics',
      () async {
        final database = AppDatabase.forTesting(NativeDatabase.memory());
        try {
          final repository = StudyRepository(database);
          await repository.syncBundledQuestions([_question('q1')]);
          final session = await repository.startSession(
            questionLimit: 1,
            pomodoroConfig: _custom,
          );
          await repository.saveAnswer(
            sessionId: session.id,
            questionId: 'q1',
            optionId: 'B',
          );
          await repository.completeSession(session.id);

          final progress = await repository.loadStudyProgress();
          expect(progress.completedSessions, 1);
          expect(progress.correctAnswers, 1);
          expect(progress.streakDays, 1);
          expect(progress.bestStreakDays, 1);
          expect(progress.xp, 35 + progress.streakBonusXp);
        } finally {
          await database.close();
        }
      },
    );

    test('an abandoned pomodoro session awards nothing', () async {
      final database = AppDatabase.forTesting(NativeDatabase.memory());
      try {
        final repository = StudyRepository(database);
        await repository.syncBundledQuestions([_question('q1')]);
        final session = await repository.startSession(
          questionLimit: 1,
          pomodoroConfig: _custom,
        );
        await repository.abandonSession(session.id);

        final progress = await repository.loadStudyProgress();
        expect(progress.completedSessions, 0);
        expect(progress.correctAnswers, 0);
        expect(progress.xp, 0);
        expect(progress.streakDays, 0);
        // The timer is never created by the repository, so no focus credit.
        expect(await PomodoroRepository(database).todayFocusSeconds(), 0);
      } finally {
        await database.close();
      }
    });

    test(
      'the existing dashboard still loads alongside a pomodoro session',
      () async {
        final database = AppDatabase.forTesting(NativeDatabase.memory());
        try {
          final repository = StudyRepository(database);
          await repository.syncBundledQuestions([_question('q1')]);
          final session = await repository.startSession(
            questionLimit: 1,
            pomodoroConfig: _custom,
          );
          await repository.saveAnswer(
            sessionId: session.id,
            questionId: 'q1',
            optionId: 'B',
          );
          await repository.completeSession(session.id);

          final dashboard = StudyDashboardRepository(
            database,
            studies: repository,
          );
          final summary = await dashboard.loadSummary();
          expect(summary.progress.completedSessions, 1);
          expect(summary.progress.correctAnswers, 1);
          expect(summary.hasHistory, isTrue);
        } finally {
          await database.close();
        }
      },
    );
  });
}
