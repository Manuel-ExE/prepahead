import 'dart:convert';

import 'package:flutter/material.dart' show IconData, Icons;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/attempt.dart';
import '../models/question.dart';
import 'profile_service.dart';

/// Spaced-repetition state for one bookmarked question.
class FlashcardData {
  final int box; // 0 = new/again, up to 5
  final String due; // YYYY-MM-DD

  const FlashcardData({required this.box, required this.due});

  Map<String, dynamic> toJson() => {'box': box, 'due': due};

  static FlashcardData fromJson(Map<String, dynamic> json) => FlashcardData(
    box: (json['box'] as num?)?.toInt() ?? 0,
    due: json['due'] as String? ?? '',
  );
}

/// Days between reviews for each box (Leitner-style).
const List<int> flashcardIntervals = [0, 1, 3, 7, 16, 35];

/// Mastery of one topic, updated with every answered question.
class TopicMastery {
  final String subject;
  final String topic;
  final int correct;
  final int total;
  final double mastery; // 0..100

  const TopicMastery({
    required this.subject,
    required this.topic,
    required this.correct,
    required this.total,
    required this.mastery,
  });

  String get level {
    if (mastery < 40) return 'Novice';
    if (mastery < 70) return 'Learning';
    if (mastery < 85) return 'Proficient';
    return 'Mastered';
  }
}

/// Everything the app remembers about the student's progress.
class ProgressData {
  final Set<int> bookmarks;
  final Set<int> seen; // question ids attempted at least once
  final Map<String, TopicMastery> mastery; // 'subject|topic'
  final int streakCurrent;
  final int streakBest;
  final String? lastStudyDate;
  final int pomodoros;
  final int xp;
  final Map<String, String> achievements; // id -> date unlocked
  final String name;
  final String avatar;
  final bool reminderEnabled;
  final int reminderHour;
  final int reminderMinute;
  final int pomodoroFocusMin;
  final int pomodoroShortMin;
  final int pomodoroLongMin;
  final int totalAnswered;
  final int totalCorrect;
  final String? examDate; // JAMB date, YYYY-MM-DD
  final String? dailyDate; // last completed daily challenge
  final Map<int, String> notes; // question id -> personal note
  final Map<int, FlashcardData> flashcards; // question id -> SR state

  const ProgressData({
    required this.bookmarks,
    required this.seen,
    required this.mastery,
    required this.streakCurrent,
    required this.streakBest,
    required this.lastStudyDate,
    required this.pomodoros,
    required this.xp,
    required this.achievements,
    required this.name,
    required this.avatar,
    required this.reminderEnabled,
    required this.reminderHour,
    required this.reminderMinute,
    required this.pomodoroFocusMin,
    required this.pomodoroShortMin,
    required this.pomodoroLongMin,
    required this.totalAnswered,
    required this.totalCorrect,
    this.examDate,
    this.dailyDate,
    this.notes = const {},
    this.flashcards = const {},
  });

  int get answered => totalAnswered;
}

/// Persists bookmarks, topic mastery, study streak, syllabus coverage
/// (seen questions), pomodoro count and settings, XP, levels,
/// achievements and the personal profile. All on device, all offline.
class ProgressService {
  /// Storage key of the active profile, e.g. 'cbt_progress_default'.
  static Future<String> _storageKey() async {
    await ProfileService.ensure();
    return 'cbt_progress_${await ProfileService.activeProfileId()}';
  }

  static String topicKey(Question q) => '${q.subject}|${q.topic}';

  static String _dateStr(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static String today() => _dateStr(DateTime.now());

  static Future<Map<String, dynamic>> _loadRaw() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(await _storageKey());
    if (raw == null || raw.isEmpty) return {};
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  static Future<void> _saveRaw(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(await _storageKey(), jsonEncode(data));
  }

  static Future<ProgressData> load() async {
    final data = await _loadRaw();
    final streak = (data['streak'] as Map<String, dynamic>?) ?? {};
    final masteryRaw = (data['mastery'] as Map<String, dynamic>?) ?? {};
    final mastery = masteryRaw.map((key, value) {
      final m = (value as Map<String, dynamic>);
      final parts = key.split('|');
      return MapEntry(
        key,
        TopicMastery(
          subject: parts[0],
          topic: parts[1],
          correct: (m['correct'] as num?)?.toInt() ?? 0,
          total: (m['total'] as num?)?.toInt() ?? 0,
          mastery: (m['ewma'] as num?)?.toDouble() ?? 0,
        ),
      );
    });
    final profile = (data['profile'] as Map<String, dynamic>?) ?? {};
    final reminder = (data['reminder'] as Map<String, dynamic>?) ?? {};
    final pomodoro = (data['pomodoroSettings'] as Map<String, dynamic>?) ?? {};
    return ProgressData(
      bookmarks: Set<int>.from(
        List<int>.from((data['bookmarks'] as List?) ?? []),
      ),
      seen: Set<int>.from(List<int>.from((data['seen'] as List?) ?? [])),
      mastery: mastery,
      streakCurrent: (streak['current'] as num?)?.toInt() ?? 0,
      streakBest: (streak['best'] as num?)?.toInt() ?? 0,
      lastStudyDate: streak['last'] as String?,
      pomodoros: (data['pomodoros'] as num?)?.toInt() ?? 0,
      xp: (data['xp'] as num?)?.toInt() ?? 0,
      achievements: (data['achievements'] as Map<String, dynamic>? ?? {}).map(
        (k, v) => MapEntry(k, v.toString()),
      ),
      name: profile['name'] as String? ?? '',
      avatar: profile['avatar'] as String? ?? '🎓',
      reminderEnabled: reminder['enabled'] as bool? ?? false,
      reminderHour: (reminder['hour'] as num?)?.toInt() ?? 18,
      reminderMinute: (reminder['minute'] as num?)?.toInt() ?? 0,
      pomodoroFocusMin: (pomodoro['focus'] as num?)?.toInt() ?? 25,
      pomodoroShortMin: (pomodoro['short'] as num?)?.toInt() ?? 5,
      pomodoroLongMin: (pomodoro['long'] as num?)?.toInt() ?? 15,
      totalAnswered: (data['totalAnswered'] as num?)?.toInt() ?? 0,
      totalCorrect: (data['totalCorrect'] as num?)?.toInt() ?? 0,
      examDate: data['examDate'] as String?,
      dailyDate: data['dailyDate'] as String?,
      notes: ((data['notes'] as Map<String, dynamic>?) ?? {}).map(
        (k, v) => MapEntry(int.parse(k), v as String),
      ),
      flashcards: ((data['flashcards'] as Map<String, dynamic>?) ?? {}).map(
        (k, v) => MapEntry(
          int.parse(k),
          FlashcardData.fromJson(v as Map<String, dynamic>),
        ),
      ),
    );
  }

  static Future<Set<int>> loadBookmarkIds() async => (await load()).bookmarks;

  /// Bookmarks (or unbookmarks) a question. Returns true if now bookmarked.
  /// Bookmarked questions are enrolled in the flashcard schedule.
  static Future<bool> toggleBookmark(int questionId) async {
    final data = await _loadRaw();
    final list = List<int>.from((data['bookmarks'] as List?) ?? []);
    final added = !list.contains(questionId);
    if (added) {
      list.add(questionId);
    } else {
      list.remove(questionId);
    }
    data['bookmarks'] = list;

    final cards = Map<String, dynamic>.from((data['flashcards'] as Map?) ?? {});
    if (added) {
      cards['$questionId'] = {'box': 0, 'due': today()};
    } else {
      cards.remove('$questionId');
    }
    data['flashcards'] = cards;

    await _saveRaw(data);
    return added;
  }

  /// Records answered questions: marks them seen (coverage), updates
  /// topic mastery and lifetime totals, then counts the day towards
  /// the study streak.
  static Future<void> recordAnswers(List<AnswerRecord> records) async {
    if (records.isEmpty) return;
    final data = await _loadRaw();

    final seen = Set<int>.from(List<int>.from((data['seen'] as List?) ?? []));
    var correctCount = 0;
    for (final r in records) {
      seen.add(r.question.id);
      if (r.isCorrect) correctCount++;
    }
    data['seen'] = seen.toList();
    data['totalAnswered'] =
        ((data['totalAnswered'] as num?)?.toInt() ?? 0) + records.length;
    data['totalCorrect'] =
        ((data['totalCorrect'] as num?)?.toInt() ?? 0) + correctCount;

    final mastery = Map<String, dynamic>.from((data['mastery'] as Map?) ?? {});
    for (final r in records) {
      final key = topicKey(r.question);
      final m = Map<String, dynamic>.from(
        (mastery[key] as Map?) ?? {'correct': 0, 'total': 0, 'ewma': 0.0},
      );
      m['total'] = ((m['total'] as num?)?.toInt() ?? 0) + 1;
      if (r.isCorrect) {
        m['correct'] = ((m['correct'] as num?)?.toInt() ?? 0) + 1;
      }
      final total = m['total'] as int;
      final correct = m['correct'] as int;
      final result = r.isCorrect ? 100.0 : 0.0;
      // First few answers: plain accuracy. After that, a weighted
      // average where recent answers count more (EWMA).
      m['ewma'] =
          total <= 3
              ? correct / total * 100
              : ((m['ewma'] as num?)?.toDouble() ?? 0) * 0.7 + result * 0.3;
      mastery[key] = m;
    }
    data['mastery'] = mastery;
    await _saveRaw(data);

    await registerStudy();
  }

  /// Counts today towards the study streak. Call after any study activity.
  static Future<void> registerStudy() async {
    final data = await _loadRaw();
    final streak = Map<String, dynamic>.from((data['streak'] as Map?) ?? {});
    final todayKey = ProgressService.today();
    if (streak['last'] == todayKey) return; // already counted today

    final yesterday = _dateStr(
      DateTime.now().subtract(const Duration(days: 1)),
    );
    final current =
        streak['last'] == yesterday
            ? ((streak['current'] as num?)?.toInt() ?? 0) + 1
            : 1;
    final best =
        current > ((streak['best'] as num?)?.toInt() ?? 0)
            ? current
            : ((streak['best'] as num?)?.toInt() ?? 0);
    streak['last'] = todayKey;
    streak['current'] = current;
    streak['best'] = best;
    data['streak'] = streak;
    await _saveRaw(data);
  }

  /// Call when a focus session completes.
  static Future<void> registerPomodoro() async {
    final data = await _loadRaw();
    data['pomodoros'] = ((data['pomodoros'] as num?)?.toInt() ?? 0) + 1;
    await _saveRaw(data);
    await registerStudy();
  }

  /// Adds XP. Returns the new total.
  static Future<int> addXp(int amount) async {
    final data = await _loadRaw();
    final total = ((data['xp'] as num?)?.toInt() ?? 0) + amount;
    data['xp'] = total;
    await _saveRaw(data);
    return total;
  }

  /// Marks an achievement as unlocked and grants its XP reward.
  /// Returns false if it was already unlocked.
  static Future<bool> unlockAchievement(String id, int bonusXp) async {
    final data = await _loadRaw();
    final map = Map<String, dynamic>.from((data['achievements'] as Map?) ?? {});
    if (map.containsKey(id)) return false;
    map[id] = _dateStr(DateTime.now());
    data['achievements'] = map;
    data['xp'] = ((data['xp'] as num?)?.toInt() ?? 0) + bonusXp;
    await _saveRaw(data);
    return true;
  }

  /// Saves the personal profile (display name and avatar emoji).
  static Future<void> saveProfile(String name, String avatar) async {
    final data = await _loadRaw();
    data['profile'] = {'name': name, 'avatar': avatar};
    await _saveRaw(data);
  }

  /// Saves the daily study reminder settings.
  static Future<void> saveReminder(bool enabled, int hour, int minute) async {
    final data = await _loadRaw();
    data['reminder'] = {'enabled': enabled, 'hour': hour, 'minute': minute};
    await _saveRaw(data);
  }

  /// Saves flexible pomodoro durations.
  static Future<void> savePomodoroSettings(
    int focusMin,
    int shortMin,
    int longMin,
  ) async {
    final data = await _loadRaw();
    data['pomodoroSettings'] = {
      'focus': focusMin,
      'short': shortMin,
      'long': longMin,
    };
    await _saveRaw(data);
  }

  /// Saves the JAMB exam date for the home-screen countdown.
  static Future<void> saveExamDate(String? isoDate) async {
    final data = await _loadRaw();
    if (isoDate == null) {
      data.remove('examDate');
    } else {
      data['examDate'] = isoDate;
    }
    await _saveRaw(data);
  }

  /// Marks today's daily challenge as done.
  static Future<void> markDailyDone() async {
    final data = await _loadRaw();
    data['dailyDate'] = today();
    await _saveRaw(data);
  }

  /// Saves or clears a personal note on a question.
  static Future<void> saveNote(int questionId, String note) async {
    final data = await _loadRaw();
    final notes = Map<String, dynamic>.from((data['notes'] as Map?) ?? {});
    if (note.trim().isEmpty) {
      notes.remove('$questionId');
    } else {
      notes['$questionId'] = note.trim();
    }
    data['notes'] = notes;
    await _saveRaw(data);
  }

  /// Records a flashcard review. [remembered] moves the card up a box
  /// (longer interval); forgetting drops it back to box 0 for today.
  static Future<void> reviewFlashcard(int questionId, bool remembered) async {
    final data = await _loadRaw();
    final cards = Map<String, dynamic>.from((data['flashcards'] as Map?) ?? {});
    final current = FlashcardData.fromJson(
      Map<String, dynamic>.from(cards['$questionId'] as Map? ?? {}),
    );
    final box = remembered ? (current.box + 1).clamp(0, 5) : 0;
    final due = DateTime.now().add(Duration(days: flashcardIntervals[box]));
    cards['$questionId'] = {'box': box, 'due': _dateStr(due)};
    data['flashcards'] = cards;
    await _saveRaw(data);
    await registerStudy();
  }

  /// Flashcard ids due today or earlier (from bookmarked questions).
  static Future<List<int>> dueFlashcardIds() async {
    final p = await load();
    final todayKey = ProgressService.today();
    return p.flashcards.entries
        .where(
          (e) =>
              p.bookmarks.contains(e.key) &&
              e.value.due.compareTo(todayKey) <= 0,
        )
        .map((e) => e.key)
        .toList();
  }
}
