/// Configurable Pomodoro support for PrepAhead.
///
/// This extends the Pomodoro rhythm that already ships with the practice
/// session screen — it does not replace it. Everything here is a pure,
/// deterministic value model so the timer can be reasoned about (and tested)
/// without a widget tree, a clock tick or a database.
///
/// All state is serialised to JSON and stored in the existing `AppSettings`
/// table, exactly like the revision, flashcard and achievement state, so no
/// Drift schema migration is required. The timer always reconciles against
/// wall-clock elapsed time rather than counting periodic ticks.
library;

/// The user-tunable shape of a Pomodoro rhythm.
class PomodoroConfig {
  const PomodoroConfig({
    required this.focusMinutes,
    required this.shortBreakMinutes,
    required this.longBreakMinutes,
    required this.cyclesBeforeLongBreak,
  });

  /// The two presets that already exist in the app, kept so existing choices
  /// keep the same meaning.
  static const PomodoroConfig shortStudy = PomodoroConfig(
    focusMinutes: 25,
    shortBreakMinutes: 5,
    longBreakMinutes: 15,
    cyclesBeforeLongBreak: 4,
  );

  static const PomodoroConfig longStudy = PomodoroConfig(
    focusMinutes: 50,
    shortBreakMinutes: 10,
    longBreakMinutes: 25,
    cyclesBeforeLongBreak: 3,
  );

  static const int minFocusMinutes = 5;
  static const int maxFocusMinutes = 120;
  static const int minBreakMinutes = 1;
  static const int maxBreakMinutes = 60;
  static const int minCyclesBeforeLongBreak = 2;
  static const int maxCyclesBeforeLongBreak = 8;

  final int focusMinutes;
  final int shortBreakMinutes;
  final int longBreakMinutes;
  final int cyclesBeforeLongBreak;

  int get focusSeconds => focusMinutes * 60;
  int get shortBreakSeconds => shortBreakMinutes * 60;
  int get longBreakSeconds => longBreakMinutes * 60;

  int get focusMs => focusSeconds * 1000;

  /// Clamps every field into a supported, sensible range. Used before the
  /// config is saved or a session is started so a bad value can never reach
  /// the timer.
  PomodoroConfig normalized() => PomodoroConfig(
    focusMinutes: focusMinutes.clamp(minFocusMinutes, maxFocusMinutes),
    shortBreakMinutes: shortBreakMinutes.clamp(
      minBreakMinutes,
      maxBreakMinutes,
    ),
    longBreakMinutes: longBreakMinutes.clamp(minBreakMinutes, maxBreakMinutes),
    cyclesBeforeLongBreak: cyclesBeforeLongBreak.clamp(
      minCyclesBeforeLongBreak,
      maxCyclesBeforeLongBreak,
    ),
  );

  PomodoroConfig copyWith({
    int? focusMinutes,
    int? shortBreakMinutes,
    int? longBreakMinutes,
    int? cyclesBeforeLongBreak,
  }) => PomodoroConfig(
    focusMinutes: focusMinutes ?? this.focusMinutes,
    shortBreakMinutes: shortBreakMinutes ?? this.shortBreakMinutes,
    longBreakMinutes: longBreakMinutes ?? this.longBreakMinutes,
    cyclesBeforeLongBreak: cyclesBeforeLongBreak ?? this.cyclesBeforeLongBreak,
  );

  factory PomodoroConfig.fromJson(Map<String, dynamic> json) =>
      PomodoroConfig(
        focusMinutes: _asInt(json['focusMinutes'], shortStudy.focusMinutes),
        shortBreakMinutes: _asInt(
          json['shortBreakMinutes'],
          shortStudy.shortBreakMinutes,
        ),
        longBreakMinutes: _asInt(
          json['longBreakMinutes'],
          shortStudy.longBreakMinutes,
        ),
        cyclesBeforeLongBreak: _asInt(
          json['cyclesBeforeLongBreak'],
          shortStudy.cyclesBeforeLongBreak,
        ),
      ).normalized();

  Map<String, Object?> toJson() => {
    'focusMinutes': focusMinutes,
    'shortBreakMinutes': shortBreakMinutes,
    'longBreakMinutes': longBreakMinutes,
    'cyclesBeforeLongBreak': cyclesBeforeLongBreak,
  };
}

/// The stage a running Pomodoro timer is in. A separate, finer-grained enum
/// (rather than the stored `PomodoroPhase`) lets long breaks be modelled
/// without touching the persisted session columns.
enum PomodoroStage { focus, shortBreak, longBreak }

extension PomodoroStageValues on PomodoroStage {
  bool get isBreak => this != PomodoroStage.focus;

  String get label => switch (this) {
    PomodoroStage.focus => 'Focus',
    PomodoroStage.shortBreak => 'Break',
    PomodoroStage.longBreak => 'Long break',
  };

  String get storageValue => switch (this) {
    PomodoroStage.focus => 'focus',
    PomodoroStage.shortBreak => 'shortBreak',
    PomodoroStage.longBreak => 'longBreak',
  };
}

PomodoroStage? pomodoroStageFromStorage(String? value) => switch (value) {
  'focus' => PomodoroStage.focus,
  'shortBreak' => PomodoroStage.shortBreak,
  'longBreak' => PomodoroStage.longBreak,
  _ => null,
};

/// The complete, self-contained state of one running timer.
///
/// [remainingMs] is the remaining time of the *current* segment measured from
/// [runningSinceMs]; when the timer is paused `runningSinceMs` is null and
/// [remainingMs] is frozen. This is why a paused timer never keeps counting.
class PomodoroTimerState {
  const PomodoroTimerState({
    required this.sessionId,
    required this.config,
    required this.stage,
    required this.cyclesCompleted,
    required this.remainingMs,
    required this.awaitingStart,
    this.runningSinceMs,
    required this.startedAtMs,
  });

  final String sessionId;
  final PomodoroConfig config;
  final PomodoroStage stage;

  /// Focus blocks finished so far. Breaks never increment this.
  final int cyclesCompleted;

  final int remainingMs;

  /// True for a stage the timer has reached but not yet started, so phase
  /// transitions always wait for the student rather than surprising them.
  final bool awaitingStart;

  /// When non-null the timer is running; the segment began at this instant.
  final int? runningSinceMs;

  final int startedAtMs;

  bool get isRunning => runningSinceMs != null;

  int get durationMs => switch (stage) {
    PomodoroStage.focus => config.focusMs,
    PomodoroStage.shortBreak => config.shortBreakSeconds * 1000,
    PomodoroStage.longBreak => config.longBreakSeconds * 1000,
  };

  /// Remaining time given the wall clock. Never negative.
  int remainingAt(int nowMs) {
    final since = runningSinceMs;
    if (since == null) return remainingMs < 0 ? 0 : remainingMs;
    final remaining = remainingMs - (nowMs - since);
    return remaining < 0 ? 0 : remaining;
  }

  bool isExpiredAt(int nowMs) => remainingAt(nowMs) <= 0;

  /// A fresh focus block, already running.
  PomodoroTimerState startedAt(int nowMs) => PomodoroTimerState(
    sessionId: sessionId,
    config: config,
    stage: PomodoroStage.focus,
    cyclesCompleted: 0,
    remainingMs: config.focusMs,
    awaitingStart: false,
    runningSinceMs: nowMs,
    startedAtMs: nowMs,
  );

  /// Freezes a running timer. A paused timer keeps its remaining time and stops
  /// counting until [resumedAt].
  PomodoroTimerState pausedAt(int nowMs) {
    if (runningSinceMs == null) return this;
    return copyWith(
      remainingMs: remainingAt(nowMs),
      runningSinceMs: null,
      clearRunningSince: true,
      awaitingStart: false,
    );
  }

  PomodoroTimerState resumedAt(int nowMs) {
    if (runningSinceMs != null) return this;
    return copyWith(
      runningSinceMs: nowMs,
      awaitingStart: false,
      clearRunningSince: false,
    );
  }

  /// Restarts from the beginning of a focus block. Clears banked cycles but
  /// never credits anything, so a reset cannot manufacture study time.
  PomodoroTimerState resetAt(int nowMs) => startedAt(nowMs);

  /// Completes the current stage exactly once and moves to the next stage,
  /// leaving it paused ([awaitingStart]) so the student chooses when to begin.
  ///
  /// Returns the next stage, the completed stage and the focused time that
  /// should be credited. Only a completed *focus* block credits time; breaks
  /// credit nothing, which is what keeps break time out of the study total.
  PomodoroAdvance advanceAfterExpiry(int nowMs) {
    final completed = stage;
    final creditedFocusMs =
        completed == PomodoroStage.focus ? config.focusMs : 0;
    final nextCycles =
        cyclesCompleted + (completed == PomodoroStage.focus ? 1 : 0);
    final nextStage = nextStageAfter(completed, nextCycles);
    return PomodoroAdvance(
      completed: completed,
      creditedFocusMs: creditedFocusMs,
      state: PomodoroTimerState(
        sessionId: sessionId,
        config: config,
        stage: nextStage,
        cyclesCompleted: nextCycles,
        remainingMs: _durationMsFor(nextStage),
        awaitingStart: true,
        runningSinceMs: null,
        startedAtMs: startedAtMs,
      ),
    );
  }

  /// The stage that follows [completed]. A focus block yields a long break
  /// once [cyclesCompleted] is a multiple of the configured cadence, otherwise
  /// a short break; any break yields the next focus block.
  PomodoroStage nextStageAfter(PomodoroStage completed, int cyclesCompleted) {
    if (completed == PomodoroStage.focus) {
      return cyclesCompleted % config.cyclesBeforeLongBreak == 0
          ? PomodoroStage.longBreak
          : PomodoroStage.shortBreak;
    }
    return PomodoroStage.focus;
  }

  /// Jumps straight back to a running focus block (used to skip a break).
  PomodoroTimerState skipToFocusAt(int nowMs) => PomodoroTimerState(
    sessionId: sessionId,
    config: config,
    stage: PomodoroStage.focus,
    cyclesCompleted: cyclesCompleted,
    remainingMs: config.focusMs,
    awaitingStart: false,
    runningSinceMs: nowMs,
    startedAtMs: startedAtMs,
  );

  int _durationMsFor(PomodoroStage stage) => switch (stage) {
    PomodoroStage.focus => config.focusMs,
    PomodoroStage.shortBreak => config.shortBreakSeconds * 1000,
    PomodoroStage.longBreak => config.longBreakSeconds * 1000,
  };

  PomodoroTimerState copyWith({
    PomodoroConfig? config,
    PomodoroStage? stage,
    int? cyclesCompleted,
    int? remainingMs,
    bool? awaitingStart,
    int? runningSinceMs,
    bool clearRunningSince = false,
    int? startedAtMs,
  }) => PomodoroTimerState(
    sessionId: sessionId,
    config: config ?? this.config,
    stage: stage ?? this.stage,
    cyclesCompleted: cyclesCompleted ?? this.cyclesCompleted,
    remainingMs: remainingMs ?? this.remainingMs,
    awaitingStart: awaitingStart ?? this.awaitingStart,
    runningSinceMs:
        clearRunningSince ? null : (runningSinceMs ?? this.runningSinceMs),
    startedAtMs: startedAtMs ?? this.startedAtMs,
  );

  factory PomodoroTimerState.fromJson(Map<String, dynamic> json) {
    final config = PomodoroConfig.fromJson(
      (json['config'] as Map?)?.cast<String, dynamic>() ??
          const <String, dynamic>{},
    );
    final stage =
        pomodoroStageFromStorage(json['stage'] as String?) ??
        PomodoroStage.focus;
    return PomodoroTimerState(
      sessionId: json['sessionId'] as String? ?? '',
      config: config,
      stage: stage,
      cyclesCompleted: _asInt(json['cyclesCompleted'], 0),
      remainingMs: _asInt(json['remainingMs'], config.focusMs),
      awaitingStart: json['awaitingStart'] == true,
      runningSinceMs:
          json['runningSinceMs'] is num
              ? (json['runningSinceMs'] as num).toInt()
              : null,
      startedAtMs: _asInt(json['startedAtMs'], 0),
    );
  }

  Map<String, Object?> toJson() => {
    'sessionId': sessionId,
    'config': config.toJson(),
    'stage': stage.storageValue,
    'cyclesCompleted': cyclesCompleted,
    'remainingMs': remainingMs,
    'awaitingStart': awaitingStart,
    'runningSinceMs': runningSinceMs,
    'startedAtMs': startedAtMs,
  };
}

/// The outcome of completing one expired stage.
class PomodoroAdvance {
  const PomodoroAdvance({
    required this.state,
    required this.completed,
    required this.creditedFocusMs,
  });

  final PomodoroTimerState state;
  final PomodoroStage completed;

  /// Focused milliseconds that should be added to the daily total. Zero for a
  /// completed break.
  final int creditedFocusMs;
}

/// What a student chose on the study-rhythm screen: a rhythm, how many
/// questions to draw, and an optional subject scope (null or empty means every
/// subject).
class PomodoroLaunch {
  const PomodoroLaunch({
    required this.config,
    this.questionLimit = 10,
    this.subjectIds,
  });

  final PomodoroConfig config;
  final int questionLimit;
  final List<String>? subjectIds;

  List<String>? get normalizedSubjectIds =>
      (subjectIds == null || subjectIds!.isEmpty) ? null : subjectIds;
}

/// Local calendar-day key (`YYYY-MM-DD`) for a wall-clock instant, used to
/// bucket focused study time without a timezone-heavy date library.
String pomodoroDateKey(int epochMs) {
  final date = DateTime.fromMillisecondsSinceEpoch(epochMs);
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '${date.year}-$month-$day';
}

int _asInt(Object? value, int fallback) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse('$value') ?? fallback;
}
