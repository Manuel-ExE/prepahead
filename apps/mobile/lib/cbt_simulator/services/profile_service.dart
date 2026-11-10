import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// A named profile on this device (e.g. one per sibling).
class StudentProfile {
  final String id;
  final String name;
  final String avatar;

  const StudentProfile({
    required this.id,
    required this.name,
    required this.avatar,
  });

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'avatar': avatar};

  factory StudentProfile.fromJson(Map<String, dynamic> json) => StudentProfile(
    id: json['id'] as String,
    name: json['name'] as String,
    avatar: json['avatar'] as String,
  );
}

/// Manages the list of profiles and which one is active. All progress
/// and attempt storage keys are prefixed with the active profile id,
/// so each profile has completely separate data.
class ProfileService {
  static const _profilesKey = 'cbt_profiles';
  static const _activeKey = 'cbt_active_profile';
  static const _legacyProgressKey = 'cbt_progress';
  static const _legacyAttemptsKey = 'cbt_attempts';

  static bool _ensured = false;

  /// Creates the default profile on first run and migrates any
  /// pre-multi-profile data into it. Idempotent.
  static Future<void> ensure() async {
    if (_ensured) return;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString(_profilesKey) == null) {
      final hasLegacy =
          prefs.getString(_legacyProgressKey) != null ||
          prefs.getString(_legacyAttemptsKey) != null;
      const id = 'default';
      await prefs.setString(
        _profilesKey,
        jsonEncode([
          {'id': id, 'name': 'Player 1', 'avatar': '🎓'},
        ]),
      );
      await prefs.setString(_activeKey, id);
      if (hasLegacy) {
        final progress = prefs.getString(_legacyProgressKey);
        if (progress != null) {
          await prefs.setString('cbt_progress_$id', progress);
        }
        final attempts = prefs.getString(_legacyAttemptsKey);
        if (attempts != null) {
          await prefs.setString('cbt_attempts_$id', attempts);
        }
      }
    }
    if (prefs.getString(_activeKey) == null) {
      final profiles = await listProfiles();
      if (profiles.isNotEmpty) {
        await prefs.setString(_activeKey, profiles.first.id);
      }
    }
    _ensured = true;
  }

  static Future<List<StudentProfile>> listProfiles() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_profilesKey);
    if (raw == null) return [];
    final list = jsonDecode(raw) as List;
    return list
        .map((e) => StudentProfile.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  static Future<String> activeProfileId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_activeKey) ?? 'default';
  }

  static Future<StudentProfile?> activeProfile() async {
    final id = await activeProfileId();
    final profiles = await listProfiles();
    for (final p in profiles) {
      if (p.id == id) return p;
    }
    return profiles.isEmpty ? null : profiles.first;
  }

  static Future<void> switchProfile(String id) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_activeKey, id);
  }

  static Future<StudentProfile> createProfile(
    String name,
    String avatar,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final profiles = await listProfiles();
    final id = 'p${DateTime.now().millisecondsSinceEpoch}';
    final profile = StudentProfile(id: id, name: name, avatar: avatar);
    profiles.add(profile);
    await prefs.setString(
      _profilesKey,
      jsonEncode(profiles.map((p) => p.toJson()).toList()),
    );
    return profile;
  }

  static Future<void> deleteProfile(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final profiles = await listProfiles();
    if (profiles.length <= 1) return; // never delete the last profile
    profiles.removeWhere((p) => p.id == id);
    await prefs.setString(
      _profilesKey,
      jsonEncode(profiles.map((p) => p.toJson()).toList()),
    );
    await prefs.remove('cbt_progress_$id');
    await prefs.remove('cbt_attempts_$id');
    if (prefs.getString(_activeKey) == id) {
      await prefs.setString(_activeKey, profiles.first.id);
    }
  }

  /// All storage keys that belong to profile data (used by backup).
  static Future<List<String>> profileKeys() async {
    final prefs = await SharedPreferences.getInstance();
    await ensure();
    return prefs
        .getKeys()
        .where(
          (k) =>
              k.startsWith('cbt_progress_') ||
              k.startsWith('cbt_attempts_') ||
              k == _profilesKey ||
              k == _activeKey,
        )
        .toList();
  }
}
