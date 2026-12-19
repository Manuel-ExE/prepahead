import 'dart:convert';

import 'package:http/http.dart' as http;

import 'question_pack_validator.dart';
import 'study_repository.dart';

/// Downloads and imports remote question packs while preserving the
/// offline-first guarantee and never overwriting existing question IDs.
///
/// Configure [manifestUrl] to point at your hosted manifest before shipping.
class QuestionPackService {
  QuestionPackService(this.repository, {this.manifestUrl = defaultManifestUrl});

  final StudyRepository repository;

  /// Replace this with your real manifest URL (Firebase Storage, R2, etc.).
  static const defaultManifestUrl =
      'https://example.com/prepahead/packs/manifest.json';

  final String manifestUrl;

  /// Returns true when new questions were imported.
  Future<bool> checkAndDownloadLatest() async {
    final manifestRes = await http
        .get(Uri.parse(manifestUrl))
        .timeout(const Duration(seconds: 15));

    if (manifestRes.statusCode != 200) {
      throw Exception(
        'Could not reach the update server (HTTP ${manifestRes.statusCode}).',
      );
    }

    final dynamic decoded;
    try {
      decoded = jsonDecode(manifestRes.body);
    } on FormatException {
      throw const FormatException('Update manifest is not valid JSON.');
    }

    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Update manifest must be a JSON object.');
    }

    final packs = decoded['packs'];
    if (packs is! List || packs.isEmpty) {
      throw const FormatException('Update manifest has no packs.');
    }

    final pack = packs.first;
    if (pack is! Map<String, dynamic>) {
      throw const FormatException('Pack entry must be an object.');
    }

    final packVersion = (pack['version'] as String?)?.trim();
    final packUrl = (pack['url'] as String?)?.trim();
    final questionCount = pack['questionCount'] is int
        ? pack['questionCount'] as int
        : 0;

    if (packVersion == null ||
        packVersion.isEmpty ||
        packUrl == null ||
        packUrl.isEmpty) {
      throw const FormatException(
        'Pack entry is missing version or url.',
      );
    }

    final alreadyHave = await repository.isBundledPackVersionSynced(
      packVersion: packVersion,
      minimumQuestionCount: questionCount,
    );
    if (alreadyHave) return false;

    final packRes = await http
        .get(Uri.parse(packUrl))
        .timeout(const Duration(seconds: 45));

    if (packRes.statusCode != 200) {
      throw Exception(
        'Failed to download question pack (HTTP ${packRes.statusCode}).',
      );
    }

    final packSource = packRes.body;
    final questions = parseQuestionPack(packSource);

    await repository.syncBundledQuestionsIfChanged(
      packSource: packSource,
      questions: questions,
      packVersion: packVersion,
    );

    await repository.saveRemotePackMetadata(
      packId: (pack['id'] as String?)?.trim() ?? 'jamb-core',
      packVersion: packVersion,
      lastCheckedMs: DateTime.now().millisecondsSinceEpoch,
    );

    return true;
  }
}
