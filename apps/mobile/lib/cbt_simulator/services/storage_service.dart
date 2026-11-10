import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/attempt.dart';
import 'profile_service.dart';

/// Persists finished attempts on the device. Everything stays local;
/// the app never touches the network.
class StorageService {
  static const int _maxSaved = 100;

  /// Storage key of the active profile's attempt history.
  static Future<String> _storageKey() async {
    await ProfileService.ensure();
    return 'cbt_attempts_${await ProfileService.activeProfileId()}';
  }

  static Future<List<SavedAttempt>> loadAttempts() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(await _storageKey());
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List;
    return list
        .map((e) => SavedAttempt.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  static Future<void> saveAttempt(SavedAttempt attempt) async {
    final prefs = await SharedPreferences.getInstance();
    final all = await loadAttempts();
    all.insert(0, attempt); // newest first
    if (all.length > _maxSaved) {
      all.removeRange(_maxSaved, all.length);
    }
    await prefs.setString(
      await _storageKey(),
      jsonEncode(all.map((a) => a.toJson()).toList()),
    );
  }

  static Future<void> clearHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(await _storageKey());
  }
}
