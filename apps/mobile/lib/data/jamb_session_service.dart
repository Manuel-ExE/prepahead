import 'package:drift/drift.dart';

import '../models/study_models.dart';
import 'database.dart';
import 'study_repository.dart';

/// Builds and validates full UTME-style JAMB examination sessions.
///
/// Uses [StudyRepository.startSession] with subject quotas and then marks the
/// session as [SessionMode.jamb] so it remains distinguishable from ordinary
/// timed mocks in persistence, recovery, scoring and analytics.
class JambSessionService {
  JambSessionService(this.repository, this.database);

  final StudyRepository repository;
  final AppDatabase database;

  /// Inspects the local question bank for a candidate JAMB paper.
  ///
  /// [otherSubjectIds] must contain exactly three non-English subject ids.
  Future<JambAvailability> checkJambAvailability(
    List<String> otherSubjectIds,
  ) async {
    final uniqueOthers = <String>[];
    final seen = <String>{};
    for (final id in otherSubjectIds) {
      if (id == JambQuotas.englishSubjectId) {
        throw ArgumentError.value(
          id,
          'otherSubjectIds',
          'Use of English is compulsory and must not be listed again.',
        );
      }
      if (seen.add(id)) uniqueOthers.add(id);
    }
    if (uniqueOthers.length != JambQuotas.otherSubjectCount) {
      throw ArgumentError.value(
        otherSubjectIds,
        'otherSubjectIds',
        'Select exactly ${JambQuotas.otherSubjectCount} additional subjects.',
      );
    }

    final requested = <String, int>{
      JambQuotas.englishSubjectId: JambQuotas.english,
      for (final id in uniqueOthers) id: JambQuotas.otherSubject,
    };
    final available = <String, int>{};
    final warnings = <String>[];

    for (final entry in requested.entries) {
      final countExp = database.questions.id.count();
      final row = await (database.selectOnly(database.questions)
            ..addColumns([countExp])
            ..where(database.questions.subjectId.equals(entry.key)))
          .getSingle();
      final have = row.read(countExp) ?? 0;
      available[entry.key] = have;
      final name = displaySubjectName(entry.key);
      if (have == 0) {
        warnings.add('$name has no questions in the bank.');
      } else if (have < entry.value) {
        warnings.add(
          '$name has only $have questions (quota is ${entry.value}).',
        );
      }
    }

    return JambAvailability(
      requested: requested,
      available: available,
      warnings: warnings,
    );
  }

  /// Starts one consistent JAMB session and preserves generated question order.
  ///
  /// When [allowIncomplete] is false, a bank that cannot supply 180 questions
  /// throws [StateError]. When true, available questions up to each quota are
  /// used; the session is still marked [SessionMode.jamb] and is never
  /// silently presented as a complete paper.
  Future<SessionSnapshot> startJambSession({
    required List<String> otherSubjectIds,
    Duration timeLimit = JambQuotas.defaultDuration,
    bool allowIncomplete = false,
  }) async {
    final availability = await checkJambAvailability(otherSubjectIds);
    if (!availability.isComplete && !allowIncomplete) {
      throw StateError(
        'Question bank cannot supply a full ${JambQuotas.total}-question '
        'JAMB paper: ${availability.warnings.join(' ')}',
      );
    }
    if (availability.paperSize == 0) {
      throw StateError('No questions are available for the selected subjects.');
    }

    final quotas = <String, int>{
      for (final entry in availability.requested.entries)
        entry.key: () {
          final have = availability.available[entry.key] ?? 0;
          return have < entry.value ? have : entry.value;
        }(),
    };
    quotas.removeWhere((_, count) => count <= 0);

    // startSession currently validates timeLimit for timedMock only; we start
    // as timedMock then immediately re-label the row as jamb so recovery and
    // analytics can distinguish full UTME papers from ordinary mocks.
    final session = await repository.startSession(
      subjectQuotas: quotas,
      mode: SessionMode.timedMock,
      timeLimit: timeLimit,
    );

    await (database.update(database.studySessions)
          ..where((t) => t.id.equals(session.id)))
        .write(StudySessionsCompanion(mode: Value(SessionMode.jamb.name)));

    final reloaded = await repository.loadSession(session.id);
    if (reloaded == null) {
      throw StateError('JAMB session was created but could not be reloaded.');
    }
    return reloaded;
  }
}
