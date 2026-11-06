import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'study_repository.dart';

enum CloudSyncResult { skipped, downloaded, uploaded, unchanged }

/// Synchronizes the local Drift snapshot with one UID-owned Firestore document.
///
/// Firestore owns the monotonically increasing document revision. Local device
/// clocks are not compared with one another or with a server timestamp. If a
/// remote revision changed since this device last synced, remote records win
/// conflicts and local-only data is retained before the merged snapshot uploads.
final class CloudSyncService {
  CloudSyncService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  static const _documentId = 'state';
  static const _maxPayloadBytes = 900000;
  static const _syncTimeout = Duration(seconds: 20);

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  DocumentReference<Map<String, dynamic>> _stateReference(String uid) =>
      _firestore
          .collection('users')
          .doc(uid)
          .collection('sync')
          .doc(_documentId);

  Future<CloudSyncResult> sync(StudyRepository repository) async {
    final user = _auth.currentUser;
    if (user == null) return CloudSyncResult.skipped;
    final providers = user.providerData.map((info) => info.providerId).toList();
    final providerId =
        providers.contains('google.com')
            ? 'google.com'
            : providers.contains('password')
            ? 'password'
            : 'anonymous';
    final provider = switch (providerId) {
      'google.com' => 'Google',
      'password' => 'Email and password',
      _ => 'Anonymous',
    };
    final remembered = await repository.rememberAccount(
      uid: user.uid,
      provider: provider,
      email: user.email,
      displayName: user.displayName,
    );
    if (!remembered) {
      await repository.clearLocalUserData();
      await _auth.signOut();
      throw StateError('Only two accounts can be used on this device.');
    }

    final reference = _stateReference(user.uid);
    final remoteSnapshot = await reference
        .get(const GetOptions(source: Source.server))
        .timeout(_syncTimeout);
    final remoteData = remoteSnapshot.data();
    final localGeneration = await repository.loadCloudDataChangeGeneration();
    final hasLocalChanges = await repository.hasUnsyncedCloudData();
    final lastSyncedRevision = await repository.loadCloudSyncRevision(user.uid);
    final forceRemoteSync = await repository.shouldForceRemoteCloudSync();

    if (remoteData == null) {
      final revision = await _upload(
        reference,
        repository,
        expectedRevision: 0,
      );
      await repository.markCloudDataSynchronized(
        uid: user.uid,
        revision: revision,
        localGeneration: localGeneration,
      );
      return CloudSyncResult.uploaded;
    }

    final remoteRevision = _asInt(remoteData['revision']);
    final snapshot = remoteData['snapshot'];
    if (snapshot is! Map) {
      throw const FormatException('Cloud sync snapshot is invalid.');
    }
    final isVersioned = remoteRevision != null && remoteRevision > 0;
    final remoteChangedSinceLastSync =
        forceRemoteSync ||
        !isVersioned ||
        lastSyncedRevision == null ||
        remoteRevision != lastSyncedRevision;

    if (!hasLocalChanges && !remoteChangedSinceLastSync) {
      return CloudSyncResult.unchanged;
    }

    if (!hasLocalChanges) {
      await repository.importCloudData(
        Map<String, dynamic>.from(snapshot),
        preferRemoteRecords: true,
        expectedChangeGeneration: localGeneration,
      );
      if (!isVersioned) {
        // Rewrite legacy device-timestamp documents using the server-versioned
        // schema. A first sync without a saved server baseline prefers remote.
        final revision = await _upload(
          reference,
          repository,
          expectedRevision: remoteRevision ?? 0,
        );
        await repository.markCloudDataSynchronized(
          uid: user.uid,
          revision: revision,
          localGeneration: localGeneration,
        );
        return CloudSyncResult.uploaded;
      }
      await repository.markCloudDataSynchronized(
        uid: user.uid,
        revision: remoteRevision,
        localGeneration: localGeneration,
      );
      return CloudSyncResult.downloaded;
    }

    // When the server revision is unchanged, this device's pending edits are
    // the only writes since its last sync. Otherwise, remote values win. Local-
    // only records are retained in both cases.
    await repository.importCloudData(
      Map<String, dynamic>.from(snapshot),
      preferLocalSettings: !remoteChangedSinceLastSync,
      preferLocalRecords: !remoteChangedSinceLastSync,
      preferRemoteRecords: remoteChangedSinceLastSync,
      expectedChangeGeneration: localGeneration,
    );
    final revision = await _upload(
      reference,
      repository,
      expectedRevision: remoteRevision ?? 0,
    );
    await repository.markCloudDataSynchronized(
      uid: user.uid,
      revision: revision,
      localGeneration: localGeneration,
    );
    return CloudSyncResult.uploaded;
  }

  Future<int> _upload(
    DocumentReference<Map<String, dynamic>> reference,
    StudyRepository repository, {
    required int expectedRevision,
  }) async {
    final snapshot = await repository.exportCloudData();
    final encoded = jsonEncode(snapshot);
    if (utf8.encode(encoded).length > _maxPayloadBytes) {
      throw StateError('Cloud sync data is too large to upload.');
    }

    return _firestore.runTransaction<int>((transaction) async {
      final current = await transaction.get(reference);
      final currentRevision = _asInt(current.data()?['revision']) ?? 0;
      if (currentRevision != expectedRevision) {
        throw StateError(
          'Cloud data changed during sync. Retry to merge the latest revision.',
        );
      }
      final nextRevision = currentRevision + 1;
      transaction.set(reference, <String, dynamic>{
        'schemaVersion': 1,
        'revision': nextRevision,
        'updatedAt': FieldValue.serverTimestamp(),
        'snapshot': snapshot,
      });
      return nextRevision;
    }, timeout: _syncTimeout);
  }

  int? _asInt(dynamic value) => value is int ? value : int.tryParse('$value');
}
