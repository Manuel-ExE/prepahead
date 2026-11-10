import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

/// One university or polytechnic in the directory.
class Institution {
  final String name;
  final String acronym;
  final String type; // Federal / State / Private
  final String state;
  final String city;
  final int? founded;
  final String category;

  const Institution({
    required this.name,
    required this.acronym,
    required this.type,
    required this.state,
    required this.city,
    required this.founded,
    required this.category,
  });

  factory Institution.fromJson(Map<String, dynamic> json) => Institution(
        name: json['name'] as String,
        acronym: json['acronym'] as String? ?? '',
        type: json['type'] as String,
        state: json['state'] as String,
        city: json['city'] as String? ?? '',
        founded: json['founded'] as int?,
        category: json['category'] as String? ?? '',
      );
}

/// Loads the bundled Nigerian university and polytechnic directories.
/// Fully offline: the data ships with the app as JSON assets.
class DirectoryService {
  static const String _universitiesAsset =
      'assets/cbt_universities.json';
  static const String _polytechnicsAsset = 'assets/cbt_polytechnics.json';

  static List<Institution>? _universitiesCache;
  static List<Institution>? _polytechnicsCache;

  static Future<List<Institution>> loadUniversities() async {
    if (_universitiesCache != null) return _universitiesCache!;
    final raw = await rootBundle.loadString(_universitiesAsset);
    final list = jsonDecode(raw) as List;
    _universitiesCache = list
        .map((e) => Institution.fromJson(e as Map<String, dynamic>))
        .toList();
    return _universitiesCache!;
  }

  static Future<List<Institution>> loadPolytechnics() async {
    if (_polytechnicsCache != null) return _polytechnicsCache!;
    final raw = await rootBundle.loadString(_polytechnicsAsset);
    final list = jsonDecode(raw) as List;
    _polytechnicsCache = list
        .map((e) => Institution.fromJson(e as Map<String, dynamic>))
        .toList();
    return _polytechnicsCache!;
  }
}
