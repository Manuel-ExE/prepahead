import 'dart:convert';

import 'package:drift/drift.dart';

import '../models/pomodoro.dart';
import '../models/study_models.dart';
import 'database.dart';

/// Persists and drives the improved Pomodoro timer.
///
/// Strategies:
///  * The live timer is reconciled against **wall-clock elapsed time**, not
///    the number of periodic ticks, so it stays correct when the app is
///    backgrounded or reopened after a phase already ended.
///  * Every piece of state lives in the existing `AppSettings` table under its
///    own key, so no Drift schema migration is needed.
///  * Only completed focus blocks are credited, once, to a local daily ledger.
///    Breaks never count, and an abandoned focus block is never credited.
///
/// The persisted session columns (`pomodoro_phase`, `pomodoro_cycles_completed`
/// …) remain the source used by History and analytics, so those keep working
/// unchanged.
class PomodoroRepository {
  PomodoroRepository(this.database);

  final AppDatabase database;

  static const String configKey = 'pomodoro_config_v1';
  static const String timerKey = 'pomodoro_timer_v1';
  static const String dailyKey = 'pomodoro_daily_v1';

  Future<PomodoroConfig> loadConfig() async {
    final row =
        await (database.select(database.appSettings)
          ..where((table) => table.key.equals(configKey))).getSingleOrNull();
    if (row == null) return PomodoroConfig.shortStudy;
    try {
      final decoded = jsonDecode(row.value);
      if (decoded is Map<String, dynamic>) {
        return PomodoroConfig.fromJson(decoded);
      }
      if (decoded is Map) return PomodoroConfig.fromJson(decoded.cast());
    } on FormatException {
      return PomodoroConfig.shortStudy;
    }
    return PomodoroConfig.shortStudy;
  }

  Future<void> saveConfig(PomodoroConfig config) =>
      _write(configKey, jsonEncode(config.normalized().toJson()));

  Future<PomodoroTimerState?> loadTimer() async {
    final row =
        await (database.select(database.appSettings)
          ..where((table) => table.key.equals(timerKey))).getSingleOrNull();
    if (row == null) return null;
    try {
      final decoded = jsonDecode(row.value);
      if (decoded is Map<String, dynamic>) {
        return PomodoroTimerState.fromJson(decoded);
      }
      if (decoded is Map) {
        return PomodoroTimerState.fromJson(decoded.cast<String, dynamic>());
      }
    } on FormatException {
      return null;
    }
    return null;
  }

  Future<PomodoroTimerState?> loadTimerFor(String sessionId) async {
    final timer = await loadTimer();
    if (timer == null || timer.sessionId != sessionId) return null;
    return timer;
  }

  Future<void> clearTimer() => _delete(timerKey);

  /// Starts a fresh, running focus block for [sessionId].
  Future<PomodoroTimerState> start({
    required String sessionId,
    required PomodoroConfig config,
    int? nowMs,
  }) async {
    final now = nowMs ?? _now();
    final timer = PomodoroTimerState(
      sessionId: sessionId,
      config: config.normalized(),
      stage: PomodoroStage.focus,
      cyclesCompleted: 0,
      remainingMs: config.normalized().focusMs,
      awaitingStart: false,
      runningSinceMs: now,
      startedAtMs: now,
    );
    await _saveTimer(timer);
    await _mirrorSession(timer, now);
    return timer;
  }

  Future<PomodoroTimerState> pause({int? nowMs}) async {
    final now = nowMs ?? _now();
    final current = await _requireTimer();
    final next = current.pausedAt(now);
    await _saveTimer(next);
    await _mirrorSession(next, now);
    return next;
  }

  Future<PomodoroTimerState> resume({int? nowMs}) async {
    final now = nowMs ?? _now();
    final current = await _requireTimer();
    final next = current.resumedAt(now);
    await _saveTimer(next);
    await _mirrorSession(next, now);
    return next;
  }

  Future<PomodoroTimerState> reset({int? nowMs}) async {
    final now = nowMs ?? _now();
    final current = await _requireTimer();
    final next = current.resetAt(now);
    await _saveTimer(next);
    await _mirrorSession(next, now);
    return next;
  }

  /// Skips the current break and goes straight back to a running focus block.
  Future<PomodoroTimerState> skipToFocus({int? nowMs}) async {
    final now = nowMs ?? _now();
    final current = await _requireTimer();
    final next = current.skipToFocusAt(now);
    await _saveTimer(next);
    await _mirrorSession(next, now);
    return next;
  }

  /// Reconciles the timer with the wall clock.
  ///
  /// Completes at most one expired stage per call, credits a completed focus
  /// block exactly once, and always leaves the following stage paused so the
  /// student decides when to begin it. A no-op for a missing, paused or still
  /// running timer.
  Future<PomodoroReconcileResult> sync({int? nowMs}) async {
    final now = nowMs ?? _now();
    final current = await loadTimer();
    if (current == null) return const PomodoroReconcileResult(state: null);
    if (!current.isRunning || !current.isExpiredAt(now)) {
      return PomodoroReconcileResult(state: current);
    }
    final advance = current.advanceAfterExpiry(now);
    await _saveTimer(advance.state);
    await _mirrorSession(advance.state, now);
    if (advance.creditedFocusMs > 0) {
      await _creditFocus(advance.creditedFocusMs, now);
    }
    return PomodoroReconcileResult(
      state: advance.state,
      justCompleted: advance.completed,
      creditedFocusMs: advance.creditedFocusMs,
    );
  }

  /// Initialises timer state for a Pomodoro practice session created before
  /// this timer existed (or seeded directly in a test). Reuses the session's
  /// stored rhythm so an existing session is never restarted from scratch.
  Future<PomodoroTimerState?> bootstrapFromSession(
    SessionSnapshot session, {
    int? nowMs,
  }) async {
    if (!session.hasPomodoro) return null;
    final existing = await loadTimer();
    if (existing != null && existing.sessionId == session.id) return existing;

    final now = nowMs ?? _now();
    final saved = await loadConfig();
    final focusSeconds = session.pomodoroFocusSeconds ?? saved.focusSeconds;
    final breakSeconds =
        session.pomodoroBreakSeconds ?? saved.shortBreakSeconds;
    final config = PomodoroConfig(
      focusMinutes: (focusSeconds / 60).round().clamp(
        PomodoroConfig.minFocusMinutes,
        PomodoroConfig.maxFocusMinutes,
      ),
      shortBreakMinutes: (breakSeconds / 60).round().clamp(
        PomodoroConfig.minBreakMinutes,
        PomodoroConfig.maxBreakMinutes,
      ),
      longBreakMinutes: saved.longBreakMinutes,
      cyclesBeforeLongBreak: saved.cyclesBeforeLongBreak,
    );
    final onBreak = session.pomodoroPhase == PomodoroPhase.breakTime;
    final stage = onBreak ? PomodoroStage.shortBreak : PomodoroStage.focus;
    final durationMs = switch (stage) {
      PomodoroStage.focus => config.focusMs,
      PomodoroStage.shortBreak => config.shortBreakSeconds * 1000,
      PomodoroStage.longBreak => config.longBreakSeconds * 1000,
    };
    final deadline = session.deadlineAt;
    final remaining =
        deadline == null
            ? durationMs
            : deadline
                .difference(DateTime.fromMillisecondsSinceEpoch(now))
                .inMilliseconds
                .clamp(0, durationMs);
    final timer = PomodoroTimerState(
      sessionId: session.id,
      config: config,
      stage: stage,
      cyclesCompleted: session.pomodoroCyclesCompleted,
      remainingMs: remaining,
      awaitingStart: false,
      runningSinceMs: now,
      startedAtMs: session.startedAt.millisecondsSinceEpoch,
    );
    await _saveTimer(timer);
    return timer;
  }

  /// Focused seconds recorded for the local day containing [nowMs].
  Future<int> todayFocusSeconds({int? nowMs}) async {
    final ledger = await _readDaily();
    return ledger[pomodoroDateKey(nowMs ?? _now())] ?? 0;
  }

  /// A rolling summary of focused study time for the Home summary card. Breaks
  /// are never included because only completed focus blocks are credited.
  Future<PomodoroFocusSummary> summary({int days = 7, int? nowMs}) async {
    final now = nowMs ?? _now();
    final ledger = await _readDaily();
    final today = DateTime.fromMillisecondsSinceEpoch(now);
    final entries = <PomodoroDayFocus>[];
    var last7 = 0;
    for (var offset = days - 1; offset >= 0; offset--) {
      final day = DateTime(
        today.year,
        today.month,
        today.day,
      ).subtract(Duration(days: offset));
      final key = pomodoroDateKey(day.millisecondsSinceEpoch);
      final seconds = ledger[key] ?? 0;
      entries.add(PomodoroDayFocus(dateKey: key, seconds: seconds));
      last7 += seconds;
    }
    final todaySeconds = ledger[pomodoroDateKey(now)] ?? 0;
    final totalSeconds = ledger.values.fold<int>(
      0,
      (sum, value) => sum + value,
    );
    return PomodoroFocusSummary(
      todaySeconds: todaySeconds,
      windowSeconds: last7,
      totalSeconds: totalSeconds,
      days: entries,
      hasHistory: totalSeconds > 0,
    );
  }

  Future<PomodoroTimerState> _requireTimer() async {
    final timer = await loadTimer();
    if (timer == null) {
      throw StateError('There is no active Pomodoro timer.');
    }
    return timer;
  }

  Future<void> _saveTimer(PomodoroTimerState timer) =>
      _write(timerKey, jsonEncode(timer.toJson()));

  /// Writes the live timer's derived shape back onto the session row so the
  /// stored `pomodoro_phase`, `pomodoro_cycles_completed` and deadline stay
  /// faithful for History, analytics and the results screen. The live timer
  /// remains the single source of truth; this only mirrors it, and is a no-op
  /// for a session row that is not present.
  Future<void> _mirrorSession(PomodoroTimerState timer, int nowMs) async {
    if (timer.sessionId.isEmpty) return;
    final phase =
        timer.stage == PomodoroStage.focus
            ? PomodoroPhase.focus.name
            : PomodoroPhase.breakTime.name;
    await (database.update(database.studySessions)
      ..where((table) => table.id.equals(timer.sessionId))).write(
      StudySessionsCompanion(
        pomodoroPhase: Value(phase),
        pomodoroCyclesCompleted: Value(timer.cyclesCompleted),
        deadlineAtMs: Value(nowMs + timer.remainingAt(nowMs)),
        updatedAtMs: Value(nowMs),
      ),
    );
  }

  Future<void> _creditFocus(int focusMs, int nowMs) async {
    final seconds = focusMs ~/ 1000;
    if (seconds <= 0) return;
    final ledger = await _readDaily();
    final key = pomodoroDateKey(nowMs);
    ledger[key] = (ledger[key] ?? 0) + seconds;
    await _write(dailyKey, jsonEncode(ledger));
  }

  Future<Map<String, int>> _readDaily() async {
    final row =
        await (database.select(database.appSettings)
          ..where((table) => table.key.equals(dailyKey))).getSingleOrNull();
    if (row == null) return {};
    try {
      final decoded = jsonDecode(row.value);
      if (decoded is! Map) return {};
      final result = <String, int>{};
      for (final entry in decoded.entries) {
        if (entry.key is String && entry.value is num) {
          result[entry.key as String] = (entry.value as num).toInt();
        }
      }
      return result;
    } on FormatException {
      return {};
    }
  }

  Future<void> _write(String key, String value) async {
    await database
        .into(database.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(key: key, value: value),
        );
  }

  Future<void> _delete(String key) async {
    await (database.delete(database.appSettings)
      ..where((table) => table.key.equals(key))).go();
  }

  static int _now() => DateTime.now().millisecondsSinceEpoch;
}

/// The result of reconciling the timer against the wall clock.
class PomodoroReconcileResult {
  const PomodoroReconcileResult({
    required this.state,
    this.justCompleted,
    this.creditedFocusMs = 0,
  });

  final PomodoroTimerState? state;

  /// The stage that just finished, if any. Drives the completion feedback.
  final PomodoroStage? justCompleted;

  final int creditedFocusMs;

  bool get completedFocus => justCompleted == PomodoroStage.focus;
}

/// Focused study time for one local day.
class PomodoroDayFocus {
  const PomodoroDayFocus({required this.dateKey, required this.seconds});

  final String dateKey;
  final int seconds;

  int get minutes => seconds ~/ 60;
}

/// Summary of focused study time for the Home card.
class PomodoroFocusSummary {
  const PomodoroFocusSummary({
    required this.todaySeconds,
    required this.windowSeconds,
    required this.totalSeconds,
    required this.days,
    required this.hasHistory,
  });

  final int todaySeconds;
  final int windowSeconds;
  final int totalSeconds;
  final List<PomodoroDayFocus> days;
  final bool hasHistory;

  static const PomodoroFocusSummary empty = PomodoroFocusSummary(
    todaySeconds: 0,
    windowSeconds: 0,
    totalSeconds: 0,
    days: <PomodoroDayFocus>[],
    hasHistory: false,
  );

  int get todayMinutes => todaySeconds ~/ 60;
  int get windowMinutes => windowSeconds ~/ 60;
}
