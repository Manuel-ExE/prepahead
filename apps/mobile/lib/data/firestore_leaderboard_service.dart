import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'leaderboard_entry.dart';
import 'study_repository.dart';

/// Reads and manages the authenticated user's single opt-in leaderboard entry.
///
/// Public document IDs are random installation-local UUIDs, not Firebase UIDs.
/// A separate owner mapping is readable only by its anonymous account. Writes
/// are serialized so a pending publish cannot overtake an opt-out deletion.
final class FirestoreLeaderboardService {
  FirestoreLeaderboardService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  }) : _firestoreOverride = firestore,
       _authOverride = auth;

  static const int maxPageSize = 100;
  static final RegExp _publicIdPattern = RegExp(r'^[0-9a-fA-F-]{36}$');

  final FirebaseFirestore? _firestoreOverride;
  final FirebaseAuth? _authOverride;
  final GoogleSignIn _googleSignIn = GoogleSignIn();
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

  User? get currentUser => _auth.currentUser;

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  String get currentProvider {
    final providers =
        _auth.currentUser?.providerData
            .map((info) => info.providerId)
            .toList() ??
        const <String>[];
    final provider =
        providers.contains('google.com')
            ? 'google.com'
            : providers.contains('password')
            ? 'password'
            : null;
    return switch (provider) {
      'google.com' => 'Google',
      'password' => 'Email and password',
      _ => 'Anonymous',
    };
  }

  Future<void> signOut() async {
    await _auth.signOut();
    try {
      await _googleSignIn.signOut();
    } catch (_) {
      // Google sign-out is best effort when the current account is email-only.
    }
  }

  Future<void> reauthenticateWithEmailPassword({
    required String email,
    required String password,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('No account is signed in.');
    final credential = EmailAuthProvider.credential(
      email: email.trim(),
      password: password,
    );
    await user.reauthenticateWithCredential(credential);
  }

  Future<void> reauthenticateWithGoogle() async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('No account is signed in.');
    final googleAccount = await _googleSignIn.signIn();
    if (googleAccount == null) {
      throw StateError('Google reauthentication was cancelled.');
    }
    final googleAuthentication = await googleAccount.authentication;
    final credential = GoogleAuthProvider.credential(
      accessToken: googleAuthentication.accessToken,
      idToken: googleAuthentication.idToken,
    );
    await user.reauthenticateWithCredential(credential);
  }

  Future<void> deleteAccount(StudyRepository repository) async {
    final user = _auth.currentUser;
    if (user == null) return;
    final preferences = await repository.loadLeaderboardPreferences();
    await deleteMyEntry(publicEntryId: preferences.publicEntryId);
    await _firestore
        .collection('users')
        .doc(user.uid)
        .collection('sync')
        .doc('state')
        .delete();
    await user.delete();
    await repository.removeSavedAccount(user.uid);
    await repository.clearLocalUserData();
    try {
      await _googleSignIn.signOut();
    } catch (_) {
      // Best effort; FirebaseAuth is already signed out after deletion.
    }
  }

  /// Signs in anonymously for students who do not want to use Google.
  Future<User> signInAnonymously() => _ensureAnonymousUser();

  /// Signs in with Google, linking an existing anonymous account when possible.
  /// Linking preserves a student's current leaderboard ownership document.
  Future<User> signInWithGoogle() async {
    final googleAccount = await _googleSignIn.signIn();
    if (googleAccount == null) {
      throw StateError('Google sign-in was cancelled.');
    }
    final googleAuthentication = await googleAccount.authentication;
    final credential = GoogleAuthProvider.credential(
      accessToken: googleAuthentication.accessToken,
      idToken: googleAuthentication.idToken,
    );
    final current = _auth.currentUser;
    if (current?.isAnonymous == true) {
      try {
        final linked = await current!.linkWithCredential(credential);
        final user = linked.user;
        if (user != null) return user;
      } on FirebaseAuthException catch (error) {
        if (error.code == 'provider-already-linked') {
          return current!;
        }
        if (error.code == 'credential-already-in-use') {
          throw StateError(
            'This Google account is already linked to another PrepAhead '
            'installation. Continue anonymously or opt out there first.',
          );
        }
        rethrow;
      }
    }
    final signedIn = await _auth.signInWithCredential(credential);
    final user = signedIn.user;
    if (user == null) {
      throw StateError('Google sign-in did not return a Firebase user.');
    }
    return user;
  }

  /// Signs in with an existing email/password account.
  Future<User> signInWithEmailPassword({
    required String email,
    required String password,
  }) async {
    final credential = EmailAuthProvider.credential(
      email: email.trim(),
      password: password,
    );
    return _signInWithEmailCredential(credential);
  }

  /// Creates an email/password account, linking an anonymous account when
  /// possible so a current leaderboard ownership mapping is preserved.
  Future<User> createEmailPasswordAccount({
    required String email,
    required String password,
  }) async {
    final credential = EmailAuthProvider.credential(
      email: email.trim(),
      password: password,
    );
    final current = _auth.currentUser;
    if (current?.isAnonymous == true) {
      final linked = await current!.linkWithCredential(credential);
      final user = linked.user;
      if (user != null) return user;
    }
    final result = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = result.user;
    if (user == null) {
      throw StateError('Email registration did not return a Firebase user.');
    }
    return user;
  }

  Future<User> _signInWithEmailCredential(AuthCredential credential) async {
    final current = _auth.currentUser;
    if (current?.isAnonymous == true) {
      try {
        final linked = await current!.linkWithCredential(credential);
        final user = linked.user;
        if (user != null) return user;
      } on FirebaseAuthException catch (error) {
        if (error.code != 'credential-already-in-use' &&
            error.code != 'provider-already-linked') {
          rethrow;
        }
      }
    }
    final result = await _auth.signInWithCredential(credential);
    final user = result.user;
    if (user == null) {
      throw StateError('Email sign-in did not return a Firebase user.');
    }
    return user;
  }

  /// Returns the ISO Monday date (`YYYY-MM-DD`) for [date]'s calendar week.
  static String weekKeyFor(DateTime date) {
    final monday = DateTime(
      date.year,
      date.month,
      date.day,
    ).subtract(Duration(days: date.weekday - DateTime.monday));
    return '${monday.year.toString().padLeft(4, '0')}-'
        '${monday.month.toString().padLeft(2, '0')}-'
        '${monday.day.toString().padLeft(2, '0')}';
  }

  /// Reads the top entries for the week containing [date], or this week.
  Future<List<LeaderboardEntry>> getTopEntriesForCurrentWeek({
    int limit = maxPageSize,
    DateTime? date,
    StudyRepository? repository,
  }) {
    return getTopEntriesForWeek(
      weekKeyFor(date ?? DateTime.now()),
      limit: limit,
      repository: repository,
    );
  }

  /// Reads entries for the specified ISO Monday week key, highest XP first.
  /// The public model and public document path contain no Firebase UID.
  Future<List<LeaderboardEntry>> getTopEntriesForWeek(
    String weekStart, {
    int limit = maxPageSize,
    StudyRepository? repository,
  }) async {
    _validateWeekKey(weekStart);
    if (limit < 1 || limit > maxPageSize) {
      throw ArgumentError.value(
        limit,
        'limit',
        'Must be between 1 and $maxPageSize.',
      );
    }

    await _ensureAnonymousUser();
    try {
      final snapshot =
          await _entries
              .where('weekStart', isEqualTo: weekStart)
              .orderBy('weeklyXp', descending: true)
              .limit(limit)
              .get();
      final entries = List<LeaderboardEntry>.unmodifiable(
        snapshot.docs.map((document) => document.data()),
      );
      if (repository != null) {
        await repository.cacheLeaderboardEntries(
          weekStart: weekStart,
          entries: [
            for (final entry in entries)
              {
                'displayName': entry.displayName,
                'weekStart': entry.weekStart,
                'weeklyXp': entry.weeklyXp,
                'currentStreak': entry.currentStreak,
              },
          ],
        );
      }
      return entries;
    } catch (error) {
      final cached =
          repository == null
              ? null
              : await repository.loadCachedLeaderboardEntries(weekStart);
      if (cached == null) rethrow;
      final entries = <LeaderboardEntry>[];
      for (final raw in cached) {
        try {
          final displayName = raw['displayName'];
          final cachedWeek = raw['weekStart'];
          final weeklyXp = raw['weeklyXp'];
          final currentStreak = raw['currentStreak'];
          if (displayName is! String ||
              cachedWeek != weekStart ||
              weeklyXp is! int ||
              currentStreak is! int) {
            continue;
          }
          LeaderboardEntry.validateValues(
            displayName: displayName,
            weekStart: cachedWeek as String,
            weeklyXp: weeklyXp,
            currentStreak: currentStreak,
          );
          entries.add(
            LeaderboardEntry(
              displayName: displayName,
              weekStart: cachedWeek,
              weeklyXp: weeklyXp,
              currentStreak: currentStreak,
            ),
          );
        } on ArgumentError {
          // Ignore malformed cache rows and continue with valid rows.
        }
      }
      if (entries.isEmpty && cached.isNotEmpty) rethrow;
      entries.sort((a, b) => b.weeklyXp.compareTo(a.weeklyXp));
      return List.unmodifiable(entries.take(limit));
    }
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
        weekStart,
        'weekStart',
        'Invalid ISO date key.',
      );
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
