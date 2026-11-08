import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'database.g.dart';

class Questions extends Table {
  TextColumn get id => text()();
  TextColumn get exam => text().withDefault(const Constant('JAMB_UTME'))();
  TextColumn get subjectId => text()();
  TextColumn get topic => text()();
  TextColumn get prompt => text()();
  TextColumn get optionsJson => text()();
  TextColumn get correctOptionId => text()();
  TextColumn get explanation => text()();
  TextColumn get sourceLabel => text()();
  IntColumn get schemaVersion => integer().withDefault(const Constant(1))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class StudySessions extends Table {
  TextColumn get id => text()();
  IntColumn get startedAtMs => integer()();
  IntColumn get updatedAtMs => integer()();
  IntColumn get currentIndex => integer().withDefault(const Constant(0))();
  TextColumn get status => text().withDefault(const Constant('in_progress'))();
  TextColumn get mode => text().withDefault(const Constant('practice'))();
  IntColumn get deadlineAtMs => integer().nullable()();
  IntColumn get pomodoroFocusSeconds => integer().nullable()();
  IntColumn get pomodoroBreakSeconds => integer().nullable()();
  TextColumn get pomodoroPhase => text().nullable()();
  IntColumn get pomodoroCyclesCompleted =>
      integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class SessionQuestions extends Table {
  TextColumn get sessionId =>
      text().references(StudySessions, #id, onDelete: KeyAction.cascade)();
  TextColumn get questionId => text().references(Questions, #id)();
  IntColumn get position => integer()();

  @override
  Set<Column<Object>> get primaryKey => {sessionId, questionId};
}

class SessionAnswers extends Table {
  TextColumn get sessionId =>
      text().references(StudySessions, #id, onDelete: KeyAction.cascade)();
  TextColumn get questionId => text().references(Questions, #id)();
  TextColumn get selectedOptionId => text().nullable()();
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column<Object>> get primaryKey => {sessionId, questionId};
}

class SessionFlags extends Table {
  TextColumn get sessionId =>
      text().references(StudySessions, #id, onDelete: KeyAction.cascade)();
  TextColumn get questionId => text().references(Questions, #id)();
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column<Object>> get primaryKey => {sessionId, questionId};
}

class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

/// One row per answered question, across every session. This is the source of
/// truth for analytics, weak-topic detection, history and XP. Never deleted
/// when a session is removed.
class QuestionAttempts extends Table {
  TextColumn get id => text()();
  TextColumn get questionId => text().references(Questions, #id)();
  TextColumn get sessionId =>
      text()
          .nullable()
          .references(StudySessions, #id, onDelete: KeyAction.setNull)();
  TextColumn get subjectId => text()();
  TextColumn get topic => text()();
  BoolColumn get correct => boolean()();
  IntColumn get timeSpentSeconds => integer().withDefault(const Constant(0))();
  IntColumn get answeredAtMs => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Completed pomodoro study sessions (focus/break config, subjects, topics).
class PomodoroSessions extends Table {
  TextColumn get id => text()();
  IntColumn get startedAtMs => integer()();
  IntColumn get completedAtMs => integer().nullable()();
  IntColumn get focusSeconds => integer()();
  IntColumn get breakSeconds => integer()();
  IntColumn get cyclesCompleted => integer().withDefault(const Constant(0))();
  TextColumn get subjectIdsJson => text()();
  TextColumn get topicIdsJson => text().withDefault(const Constant('[]'))();
  TextColumn get status => text().withDefault(const Constant('completed'))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Append-only XP ledger. Achievements and level are derived from this plus
/// attempt/pomodoro counts, so replayed syncs cannot double-award XP.
class XpLedger extends Table {
  TextColumn get id => text()();
  IntColumn get amount => integer()();
  TextColumn get reason => text()();
  TextColumn get sourceId => text()();
  IntColumn get createdAtMs => integer()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

class Achievements extends Table {
  TextColumn get code => text()();
  IntColumn get unlockedAtMs => integer()();

  @override
  Set<Column<Object>> get primaryKey => {code};
}

/// Student's saved institutions (ordered) and chosen course per institution.
class InstitutionPreferences extends Table {
  TextColumn get institutionName => text()();
  TextColumn get course => text().withDefault(const Constant(''))();
  IntColumn get position => integer()();

  @override
  Set<Column<Object>> get primaryKey => {institutionName};
}

@DriftDatabase(
  tables: [
    Questions,
    StudySessions,
    SessionQuestions,
    SessionAnswers,
    SessionFlags,
    AppSettings,
    QuestionAttempts,
    PomodoroSessions,
    XpLedger,
    Achievements,
    InstitutionPreferences,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase()
    : super(
        driftDatabase(
          name: 'prepahead.sqlite',
          native: DriftNativeOptions(
            setup: (db) {
              db.execute('PRAGMA journal_mode = WAL');
              db.execute('PRAGMA synchronous = NORMAL');
              db.execute('PRAGMA temp_store = MEMORY');
            },
          ),
        ),
      );
  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 6;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(appSettings);
      }
      if (from < 3) {
        await m.addColumn(studySessions, studySessions.mode);
        await m.addColumn(studySessions, studySessions.deadlineAtMs);
      }
      if (from < 4) {
        await m.addColumn(studySessions, studySessions.pomodoroFocusSeconds);
        await m.addColumn(studySessions, studySessions.pomodoroBreakSeconds);
        await m.addColumn(studySessions, studySessions.pomodoroPhase);
        await m.addColumn(studySessions, studySessions.pomodoroCyclesCompleted);
      }
      if (from < 5) {
        await m.createTable(sessionFlags);
      }
      if (from < 6) {
        await m.createTable(questionAttempts);
        await m.createTable(pomodoroSessions);
        await m.createTable(xpLedger);
        await m.createTable(achievements);
        await m.createTable(institutionPreferences);
      }
    },
  );
}
