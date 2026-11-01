import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'leaderboard_entry.dart';

/// Reads and manages the authenticated user's single opt-in leaderboard entry.
///
/// Public document IDs are random installation-local UUIDs, not Firebase UIDs.
/// A separate owner mapping is readable only by its anonymous account. Writes
/// are serialized so a pending publish cannot overtake an opt-out deletion.
final class FirestoreLeaderboardService {
  FirestoreLeaderboardService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestoreOverride = firestore,
        _authOverride = auth;

  static const int maxPageSize = 100;
  static final RegExp _publicIdPattern = RegExp(r'^[0-9a-fA-F-]{36}$');

  final FirebaseFirestore? _firestoreOverride;
  final FirebaseAuth? _authOverride;
  Future<void> _operationTail = Future<void>.value();
  Future<User>? _anonymousSignIn;

  FirebaseFirestore get _firestore =>
      _firestoreOverride ?? FirebaseFirestore.instance;
  FirebaseAuth get _auth => _authOverride ?? FirebaseAuth.instance;

  CollectionReference<LeaderboardEntry> get _entries => _firestore
      .collection('leaderboardEntries')
      .withConverter<LeaderboardEntry>(
        fromFirestore: LeaderboardEntry.fromFirestore,
        toFirestore: LeaderboardEntry.toFirestore,
      );

  CollectionReference<Map<String, dynamic>> get _owners =>
      _firestore.collection('leaderboardOwners');

  /// Returns the ISO Monday date (`YYYY-MM-DD`) for [date]'s calendar week.
  static String weekKeyFor(DateTime date) {
    final monday = DateTime(date.year, date.month, date.day)
        .subtract(Duration(days: date.weekday - DateTime.monday));
    return '${monday.year.toString().padLeft(4, '0')}-'
        '${monday.month.toString().padLeft(2, '0')}-'
        '${monday.day.toString().padLeft(2, '0')}';
  }

  /// Reads the top entries for the week containing [date], or this week.
  Future<List<LeaderboardEntry>> getTopEntriesForCurrentWeek({
    int limit = maxPageSize,
    DateTime? date,
  }) {
    return getTopEntriesForWeek(weekKeyFor(date ?? DateTime.now()),
        limit: limit);
  }

  /// Reads entries for the specified ISO Monday week key, highest XP first.
  /// The public model and public document path contain no Firebase UID.
  Future<List<LeaderboardEntry>> getTopEntriesForWeek(
    String weekStart, {
    int limit = maxPageSize,
  }) async {
    _validateWeekKey(weekStart);
    if (limit < 1 || limit > maxPageSize) {
      throw ArgumentError.value(
          limit, 'limit', 'Must be between 1 and $maxPageSize.');
    }

    await _ensureAnonymousUser();
    final snapshot = await _entries
        .where('weekStart', isEqualTo: weekStart)
        .orderBy('weeklyXp', descending: true)
        .limit(limit)
        .get();
    return List<LeaderboardEntry>.unmodifiable(
      snapshot.docs.map((document) => document.data()),
    );
  }

  /// Publishes/replaces the opt-in user's entry using a random public ID.
  ///
  /// The UID-to-random-ID mapping is stored in an owner-only collection. The
  /// public entry contains only the allowlisted alias, week, XP, streak, and
  /// server timestamp. This client does not invent the supplied study stats.
  Future<void> publishOptInEntry({
    required String publicEntryId,
    required String displayName,
    required int weeklyXp,
    required int currentStreak,
  }) {
    return _runSerially(() async {
      _validatePublicId(publicEntryId);
      final weekStart = weekKeyFor(DateTime.now());
      LeaderboardEntry.validateValues(
        displayName: displayName,
        weekStart: weekStart,
        weeklyXp: weeklyXp,
        currentStreak: currentStreak,
      );

      final user = await _ensureAnonymousUser();
      await _owners.doc(user.uid).set(<String, dynamic>{
        'publicEntryId': publicEntryId,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      final entry = LeaderboardEntry(
        displayName: displayName,
        weekStart: weekStart,
        weeklyXp: weeklyXp,
        currentStreak: currentStreak,
      );
      await _entries.doc(publicEntryId).set(entry);
    });
  }

  /// Deletes this installation's public entry and its private owner mapping.
  Future<void> deleteMyEntry({required String publicEntryId}) {
    return _runSerially(() async {
      _validatePublicId(publicEntryId);
      final user = _auth.currentUser;
      if (user == null) return;
      if (!user.isAnonymous) {
        throw StateError('Leaderboard operations require anonymous sign-in.');
      }

      final ownerRef = _owners.doc(user.uid);
      final ownerSnapshot = await ownerRef.get();
      final storedPublicId = ownerSnapshot.data()?['publicEntryId'];
      if (storedPublicId != publicEntryId) return;

      await _entries.doc(publicEntryId).delete();
      await ownerRef.delete();
    });
  }

  Future<void> _runSerially(Future<void> Function() operation) async {
    final previous = _operationTail;
    final completer = Completer<void>();
    _operationTail = completer.future;
    try {
      await previous;
      await operation();
    } finally {
      completer.complete();
    }
  }

  Future<User> _ensureAnonymousUser() {
    final currentUser = _auth.currentUser;
    if (currentUser != null) {
      if (!currentUser.isAnonymous) {
        return Future<User>.error(
          StateError('Leaderboard operations require anonymous sign-in.'),
        );
      }
      return Future<User>.value(currentUser);
    }

    final pendingSignIn = _anonymousSignIn;
    if (pendingSignIn != null) return pendingSignIn;

    final signIn = _signInAnonymously();
    _anonymousSignIn = signIn;
    return signIn.whenComplete(() {
      if (identical(_anonymousSignIn, signIn)) _anonymousSignIn = null;
    });
  }

  Future<User> _signInAnonymously() async {
    final credential = await _auth.signInAnonymously();
    final user = credential.user;
    if (user == null || !user.isAnonymous) {
      throw StateError('Anonymous sign-in did not return an anonymous user.');
    }
    return user;
  }

  static void _validatePublicId(String publicEntryId) {
    if (!_publicIdPattern.hasMatch(publicEntryId)) {
      throw ArgumentError.value(publicEntryId, 'publicEntryId', 'Invalid ID.');
    }
  }

  static void _validateWeekKey(String weekStart) {
    if (!RegExp(r'^[0-9]{4}-[0-9]{2}-[0-9]{2}$').hasMatch(weekStart)) {
      throw ArgumentError.value(
          weekStart, 'weekStart', 'Invalid ISO date key.');
    }
    final parsed = DateTime.tryParse(weekStart);
    if (parsed == null ||
        parsed.weekday != DateTime.monday ||
        weekKeyFor(parsed) != weekStart) {
      throw ArgumentError.value(
        weekStart,
        'weekStart',
        'Must be a valid ISO Monday date key.',
      );
    }
  }
}
