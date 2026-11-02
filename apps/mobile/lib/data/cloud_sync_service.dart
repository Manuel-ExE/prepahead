import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'study_repository.dart';

enum CloudSyncResult { skipped, downloaded, uploaded, unchanged }

/// Synchronizes the local Drift snapshot with one UID-owned Firestore document.
///
/// The local change timestamp provides a simple last-writer-wins policy. The
/// document contains no question text or answer keys; question IDs are
/// resolved against the bundled question pack on each device.
final class CloudSyncService {
  CloudSyncService({FirebaseFirestore? firestore, FirebaseAuth? auth})
      : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  static const _documentId = 'state';
  static const _maxPayloadBytes = 900000;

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
    final providerId = providers.contains('google.com')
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
    final remoteSnapshot = await reference.get();
    final localChangedAt = await repository.loadCloudDataChangedAt();
    final remoteData = remoteSnapshot.data();

    if (remoteData == null) {
      final now = DateTime.now().millisecondsSinceEpoch;
      await _upload(reference, repository, now);
      await repository.markCloudDataSynchronized(now);
      return CloudSyncResult.uploaded;
    }

    final remoteChangedAt = _asInt(remoteData['updatedAtMs']);
    if (remoteChangedAt == null) {
      throw const FormatException('Cloud sync document has no timestamp.');
    }

    if (localChangedAt != null && localChangedAt > remoteChangedAt) {
      final now = DateTime.now().millisecondsSinceEpoch;
      await _upload(reference, repository, now);
      await repository.markCloudDataSynchronized(now);
      return CloudSyncResult.uploaded;
    }

    if (localChangedAt == null || remoteChangedAt > localChangedAt) {
      final snapshot = remoteData['snapshot'];
      if (snapshot is! Map) {
        throw const FormatException('Cloud sync snapshot is invalid.');
      }
      await repository.importCloudData(
        Map<String, dynamic>.from(snapshot),
      );
      await repository.markCloudDataSynchronized(remoteChangedAt);
      return CloudSyncResult.downloaded;
    }

    return CloudSyncResult.unchanged;
  }

  Future<void> _upload(
    DocumentReference<Map<String, dynamic>> reference,
    StudyRepository repository,
    int updatedAtMs,
  ) async {
    final snapshot = await repository.exportCloudData();
    final payload = <String, dynamic>{
      'schemaVersion': 1,
      'updatedAtMs': updatedAtMs,
      'snapshot': snapshot,
    };
    final encoded = jsonEncode(payload);
    if (utf8.encode(encoded).length > _maxPayloadBytes) {
      throw StateError('Cloud sync data is too large to upload.');
    }
    await reference.set(payload);
  }

  int? _asInt(dynamic value) => value is int ? value : int.tryParse('$value');
}
