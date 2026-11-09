import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'database.g.dart';

class Questions extends Table {
  TextColumn get id => text()();
  TextColumn get exam => text().withDefault(const Constant('JAMB_UTME'))();
  TextColumn get subjectId => text()();
  TextColumn get topic => text()();

  /// Legacy display topic retained for saved-attempt and pack compatibility.
  TextColumn get topicId => text().nullable()();
  TextColumn get mappingStatus =>
      text().withDefault(const Constant('legacy'))();
  RealColumn get mappingConfidence => real().withDefault(const Constant(0.0))();
  TextColumn get sourceStatus =>
      text().withDefault(const Constant('unverified'))();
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

class QuestionBookmarks extends Table {
  /// Logical question reference without a foreign key so pack refreshes can
  /// retain bookmarks for questions that are temporarily absent.
  TextColumn get questionId => text()();
  IntColumn get createdAtMs => integer()();
  IntColumn get updatedAtMs => integer()();

  @override
  Set<Column<Object>> get primaryKey => {questionId};
}

class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

@DriftDatabase(
  tables: [
    Questions,
    StudySessions,
    SessionQuestions,
    SessionAnswers,
    SessionFlags,
    QuestionBookmarks,
    AppSettings,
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
  int get schemaVersion => 7;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      Future<bool> tableExists(String name) async {
        final rows =
            await m.database
                .customSelect(
                  "SELECT name FROM sqlite_master "
                  "WHERE type = 'table' AND name = ?",
                  variables: [Variable.withString(name)],
                )
                .get();
        return rows.isNotEmpty;
      }

      if (from < 2) {
        if (!await tableExists('app_settings')) {
          await m.createTable(appSettings);
        }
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
        if (await tableExists('questions')) {
          await m.addColumn(questions, questions.topicId);
          await m.addColumn(questions, questions.mappingStatus);
          await m.addColumn(questions, questions.mappingConfidence);
          await m.addColumn(questions, questions.sourceStatus);
        }
        if (!await tableExists('app_settings')) {
          await m.createTable(appSettings);
        }
        await m.database.customStatement(
          "INSERT OR REPLACE INTO app_settings (key, value) "
          "VALUES ('canonical_question_metadata_version', 'pending')",
        );
      }
      if (from < 7) {
        await m.createTable(questionBookmarks);
      }
    },
  );
}
