import 'package:cloud_firestore/cloud_firestore.dart';

/// Public, pseudonymous information shown in the weekly leaderboard.
///
/// The document ID is not included in this model, so callers cannot receive a
/// participant's Firebase UID from leaderboard reads. [updatedAt] is nullable
/// only for an entry being prepared for upload; Firestore supplies it on write.
final class LeaderboardEntry {
  const LeaderboardEntry({
    required this.displayName,
    required this.weekStart,
    required this.weeklyXp,
    required this.currentStreak,
    this.updatedAt,
  });

  static const int maxDisplayNameLength = 24;
  static const int maxWeeklyXp = 100000;
  static const int maxCurrentStreak = 10000;

  static final RegExp _displayNamePattern = RegExp(
    r'^[A-Za-z0-9][A-Za-z0-9 ._-]{0,23}$',
  );
  static final RegExp _weekStartPattern = RegExp(
    r'^[0-9]{4}-[0-9]{2}-[0-9]{2}$',
  );

  final String displayName;
  final String weekStart;
  final int weeklyXp;
  final int currentStreak;
  final DateTime? updatedAt;

  /// Decodes Firestore data without coercing malformed or unexpected values.
  static LeaderboardEntry fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
    SnapshotOptions? options,
  ) {
    final data = snapshot.data();
    if (data == null) {
      throw StateError('Leaderboard document has no data.');
    }

    _validateKeys(data);
    final displayName = _requireString(data, 'displayName');
    final weekStart = _requireString(data, 'weekStart');
    final weeklyXp = _requireInt(data, 'weeklyXp');
    final currentStreak = _requireInt(data, 'currentStreak');
    final timestamp = data['updatedAt'];
    if (timestamp is! Timestamp) {
      throw const FormatException('Invalid leaderboard field: updatedAt.');
    }

    validateValues(
      displayName: displayName,
      weekStart: weekStart,
      weeklyXp: weeklyXp,
      currentStreak: currentStreak,
    );

    return LeaderboardEntry(
      displayName: displayName,
      weekStart: weekStart,
      weeklyXp: weeklyXp,
      currentStreak: currentStreak,
      updatedAt: timestamp.toDate(),
    );
  }

  /// Encodes only the approved public fields and always requests a server time.
  static Map<String, dynamic> toFirestore(
    LeaderboardEntry entry,
    SetOptions? options,
  ) {
    validateValues(
      displayName: entry.displayName,
      weekStart: entry.weekStart,
      weeklyXp: entry.weeklyXp,
      currentStreak: entry.currentStreak,
    );

    return <String, dynamic>{
      'displayName': entry.displayName,
      'weekStart': entry.weekStart,
      'weeklyXp': entry.weeklyXp,
      'currentStreak': entry.currentStreak,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  /// Validates values consistently before either a read result is exposed or
  /// a write is attempted.
  static void validateValues({
    required String displayName,
    required String weekStart,
    required int weeklyXp,
    required int currentStreak,
  }) {
    if (displayName.length < 3 ||
        displayName.length > maxDisplayNameLength ||
        !_displayNamePattern.hasMatch(displayName) ||
        !RegExp(r'[A-Za-z0-9]$').hasMatch(displayName)) {
      throw ArgumentError.value(displayName, 'displayName', 'Invalid alias.');
    }
    if (!_weekStartPattern.hasMatch(weekStart)) {
      throw ArgumentError.value(
        weekStart,
        'weekStart',
        'Invalid ISO date key.',
      );
    }
    final parsedWeek = DateTime.tryParse(weekStart);
    if (parsedWeek == null ||
        _formatDate(parsedWeek) != weekStart ||
        parsedWeek.weekday != DateTime.monday) {
      throw ArgumentError.value(
        weekStart,
        'weekStart',
        'Must be a valid ISO Monday date key.',
      );
    }
    if (weeklyXp < 0 || weeklyXp > maxWeeklyXp) {
      throw ArgumentError.value(weeklyXp, 'weeklyXp', 'Out of allowed range.');
    }
    if (currentStreak < 0 || currentStreak > maxCurrentStreak) {
      throw ArgumentError.value(
        currentStreak,
        'currentStreak',
        'Out of allowed range.',
      );
    }
  }

  static void _validateKeys(Map<String, dynamic> data) {
    const expectedKeys = <String>{
      'displayName',
      'weekStart',
      'weeklyXp',
      'currentStreak',
      'updatedAt',
    };
    if (data.length != expectedKeys.length ||
        !data.keys.toSet().containsAll(expectedKeys)) {
      throw const FormatException('Unexpected leaderboard document fields.');
    }
  }

  static String _requireString(Map<String, dynamic> data, String key) {
    final value = data[key];
    if (value is! String) {
      throw FormatException('Invalid leaderboard field: $key.');
    }
    return value;
  }

  static int _requireInt(Map<String, dynamic> data, String key) {
    final value = data[key];
    if (value is! int) {
      throw FormatException('Invalid leaderboard field: $key.');
    }
    return value;
  }

  static String _formatDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
