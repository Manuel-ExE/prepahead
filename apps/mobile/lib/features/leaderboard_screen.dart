import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_palette.dart';
import '../data/cloud_sync_service.dart';
import '../data/firebase_backend_config.dart';
import '../data/firestore_leaderboard_service.dart';
import '../data/leaderboard_entry.dart';
import '../data/study_repository.dart';
import '../models/student_progress.dart';

class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({
    super.key,
    required this.repository,
    this.service,
  });

  final StudyRepository repository;
  final FirestoreLeaderboardService? service;

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  late Future<LeaderboardPreferences> _preferences;
  Future<List<LeaderboardEntry>>? _entries;
  final _aliasController = TextEditingController();
  bool _busy = false;
  String? _message;
  bool _messageIsError = false;

  bool get _isConfigured =>
      FirebaseBackendConfig.isConfigured && widget.service != null;

  @override
  void initState() {
    super.initState();
    _preferences = _loadPreferences();
    if (_isConfigured) {
      _entries = widget.service!.getTopEntriesForCurrentWeek(
        repository: widget.repository,
      );
    }
  }

  Future<LeaderboardPreferences> _loadPreferences() async {
    final preferences = await widget.repository.loadLeaderboardPreferences();
    _aliasController.text =
        preferences.displayName ?? widget.repository.createLeaderboardAlias();
    if (preferences.optOutPending && _isConfigured) {
      unawaited(_retryPendingOptOut(preferences.publicEntryId));
    }
    return preferences;
  }

  @override
  void dispose() {
    _aliasController.dispose();
    super.dispose();
  }

  Future<void> _joinOrUpdate() async {
    if (!_isConfigured) return;
    final alias = _aliasController.text.trim();
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await CloudSyncService().sync(widget.repository);
      final localPreferences =
          await widget.repository.loadLeaderboardPreferences();
      await widget.repository.saveLeaderboardPreferences(
        optedIn: true,
        displayName: alias,
      );
      final updated = LeaderboardPreferences(
        optedIn: true,
        displayName: alias,
        optOutPending: false,
        publicEntryId: localPreferences.publicEntryId,
      );
      if (mounted) {
        setState(() {
          _preferences = Future.value(updated);
          _busy = false;
          _message = 'Opt-in saved. Updating your score online…';
          _messageIsError = false;
        });
      }
      unawaited(_publishAfterOptIn(alias, localPreferences.publicEntryId));
    } catch (error) {
      if (mounted) {
        setState(() {
          _message = _friendlyError(error);
          _messageIsError = true;
        });
      }
    } finally {
      if (mounted && _busy) setState(() => _busy = false);
    }
  }

  Future<void> _joinWithGoogle() async {
    if (!_isConfigured) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await widget.service!.signInWithGoogle();
      await _joinOrUpdate();
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _message = _friendlyError(error);
          _messageIsError = true;
        });
      }
    }
  }

  Future<void> _joinWithEmailPassword() async {
    if (!_isConfigured) return;
    final input = await showDialog<_EmailAuthInput>(
      context: context,
      builder: (_) => const _EmailAuthDialog(),
    );
    if (input == null || !mounted) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      if (input.createAccount) {
        await widget.service!.createEmailPasswordAccount(
          email: input.email,
          password: input.password,
        );
      } else {
        await widget.service!.signInWithEmailPassword(
          email: input.email,
          password: input.password,
        );
      }
      await _joinOrUpdate();
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _message = _friendlyError(error);
          _messageIsError = true;
        });
      }
    }
  }

  Future<void> _publishAfterOptIn(String alias, String publicEntryId) async {
    try {
      await _publishCurrentStanding(alias, publicEntryId);
      final latest = await widget.repository.loadLeaderboardPreferences();
      if (!latest.optedIn || latest.optOutPending) {
        await widget.service!
            .deleteMyEntry(publicEntryId: latest.publicEntryId);
        await widget.repository.clearLeaderboardOptOutPending();
        final refreshed = await widget.repository.loadLeaderboardPreferences();
        if (mounted) {
          setState(() {
            _preferences = Future.value(refreshed);
          });
        }
        return;
      }
      await _reloadEntries();
      final refreshed = await widget.repository.loadLeaderboardPreferences();
      if (mounted) {
        setState(() {
          _preferences = Future.value(refreshed);
          _message = 'You are on this week’s leaderboard.';
          _messageIsError = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _message = 'Your opt-in is saved on this device. The online score '
              'will retry when the connection is available. ${_friendlyError(error)}';
          _messageIsError = true;
        });
      }
    }
  }

  Future<void> _optOut() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    final alias = _aliasController.text.trim();
    try {
      final localPreferences =
          await widget.repository.loadLeaderboardPreferences();
      await widget.repository.saveLeaderboardPreferences(
        optedIn: false,
        displayName: alias,
      );
      if (mounted) {
        setState(() {
          _preferences = Future.value(LeaderboardPreferences(
            optedIn: false,
            displayName: alias,
            optOutPending: _isConfigured,
            publicEntryId: localPreferences.publicEntryId,
          ));
          _message = _isConfigured
              ? 'You are opted out on this device. Online removal is retrying in the background.'
              : 'You are opted out. Firebase still needs setup before online entries can be managed.';
          _messageIsError = false;
          _busy = false;
        });
      }
      if (_isConfigured) {
        unawaited(_removeRemoteEntry(localPreferences.publicEntryId));
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _message =
              'Could not save your opt-out locally. ${_friendlyError(error)}';
          _messageIsError = true;
          _busy = false;
        });
      }
    }
  }

  Future<void> _removeRemoteEntry(String publicEntryId) async {
    try {
      await widget.service!.deleteMyEntry(publicEntryId: publicEntryId);
      await widget.repository.clearLeaderboardOptOutPending();
      final preferences = await widget.repository.loadLeaderboardPreferences();
      if (mounted) {
        setState(() {
          _preferences = Future.value(preferences);
          _message =
              'You left the leaderboard and your current entry was removed.';
          _messageIsError = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _message = 'You are opted out on this device, but online removal is '
              'still pending. It will retry when connected. ${_friendlyError(error)}';
          _messageIsError = true;
        });
      }
    }
  }

  Future<void> _retryPendingOptOut(String publicEntryId) async {
    await _removeRemoteEntry(publicEntryId);
  }

  Future<void> _refresh() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final preferences = await widget.repository.loadLeaderboardPreferences();
      if (preferences.optOutPending && _isConfigured) {
        unawaited(_removeRemoteEntry(preferences.publicEntryId));
      } else if (preferences.optedIn && _isConfigured) {
        await _publishCurrentStanding(
          preferences.displayName ?? _aliasController.text.trim(),
          preferences.publicEntryId,
        );
      }
      await _reloadEntries();
    } catch (error) {
      if (mounted) {
        setState(() {
          _message = _friendlyError(error);
          _messageIsError = true;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _publishCurrentStanding(
    String alias,
    String publicEntryId,
  ) async {
    final preferences = await widget.repository.loadLeaderboardPreferences();
    if (!preferences.optedIn ||
        preferences.optOutPending ||
        preferences.publicEntryId != publicEntryId) {
      return;
    }
    final progress = await widget.repository.loadStudyProgress();
    final latest = await widget.repository.loadLeaderboardPreferences();
    if (!latest.optedIn ||
        latest.optOutPending ||
        latest.publicEntryId != publicEntryId) {
      return;
    }
    await widget.service!.publishOptInEntry(
      publicEntryId: publicEntryId,
      displayName: latest.displayName ?? alias,
      weeklyXp: progress.weeklyXp,
      currentStreak: progress.streakDays,
    );
  }

  Future<void> _reloadEntries() async {
    if (!_isConfigured) return;
    final entries = widget.service!.getTopEntriesForCurrentWeek(
      repository: widget.repository,
    );
    if (mounted) setState(() => _entries = entries);
    await entries;
  }

  String _friendlyError(Object error) {
    if (error is ArgumentError) {
      return error.message?.toString() ?? 'Check the alias.';
    }
    if (error is FirebaseAuthException) {
      return switch (error.code) {
        'invalid-credential' ||
        'wrong-password' ||
        'user-not-found' =>
          'The email or password is incorrect.',
        'email-already-in-use' =>
          'This email already has an account. Choose sign in instead.',
        'invalid-email' => 'Enter a valid email address.',
        'weak-password' =>
          'Use a stronger password with at least 6 characters.',
        'too-many-requests' =>
          'Too many attempts. Please wait and try again later.',
        _ => 'Could not authenticate. Check your email and password.',
      };
    }
    return 'Could not sync the leaderboard. Check your connection and Firebase setup.';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Weekly leaderboard')),
        body: SafeArea(
          child: FutureBuilder<LeaderboardPreferences>(
            future: _preferences,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                        'Could not load leaderboard settings. ${snapshot.error}'),
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final preferences = snapshot.data!;
              return RefreshIndicator(
                onRefresh: _refresh,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                  children: [
                    _LeaderboardIntro(weekLabel: _currentWeekLabel()),
                    const SizedBox(height: 14),
                    _PrivacyNotice(
                      configured: _isConfigured,
                      optedIn: preferences.optedIn,
                    ),
                    if (!_isConfigured) ...[
                      const SizedBox(height: 12),
                      const _FirebaseSetupCard(),
                    ],
                    const SizedBox(height: 14),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Your leaderboard profile',
                                style: TextStyle(fontWeight: FontWeight.w800)),
                            const SizedBox(height: 7),
                            const Text(
                              'Choose a nickname that does not identify you. '
                              'Do not use your real name, school, phone number or email.',
                              style: TextStyle(
                                  fontSize: 12, color: AppPalette.mutedInk),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _aliasController,
                              maxLength: 24,
                              enabled: !_busy,
                              textCapitalization: TextCapitalization.words,
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'[A-Za-z0-9 ._-]'),
                                ),
                              ],
                              decoration: const InputDecoration(
                                labelText: 'Anonymous nickname',
                                hintText: 'e.g. Bright Learner 12',
                                counterText: '',
                              ),
                            ),
                            const SizedBox(height: 10),
                            if (!preferences.optedIn)
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  FilledButton.icon(
                                    onPressed: _busy ||
                                            !_isConfigured ||
                                            preferences.optOutPending
                                        ? null
                                        : _joinOrUpdate,
                                    icon: const Icon(
                                      Icons.visibility_off_outlined,
                                    ),
                                    label: const Text('Join anonymously'),
                                  ),
                                  const SizedBox(height: 8),
                                  OutlinedButton.icon(
                                    onPressed: _busy ||
                                            !_isConfigured ||
                                            preferences.optOutPending
                                        ? null
                                        : _joinWithGoogle,
                                    icon: const Icon(Icons.login_rounded),
                                    label: const Text('Join with Google'),
                                  ),
                                  const SizedBox(height: 8),
                                  TextButton.icon(
                                    onPressed: _busy ||
                                            !_isConfigured ||
                                            preferences.optOutPending
                                        ? null
                                        : _joinWithEmailPassword,
                                    icon: const Icon(Icons.email_outlined),
                                    label: const Text('Join with email'),
                                  ),
                                ],
                              )
                            else ...[
                              FilledButton.tonal(
                                onPressed: _busy || !_isConfigured
                                    ? null
                                    : _joinOrUpdate,
                                child: const Text(
                                    'Save nickname and update score'),
                              ),
                              const SizedBox(height: 8),
                              TextButton.icon(
                                onPressed: _busy ? null : _optOut,
                                icon: const Icon(Icons.visibility_off_outlined),
                                label:
                                    const Text('Opt out and remove my entry'),
                              ),
                            ],
                            if (_busy) ...[
                              const SizedBox(height: 8),
                              const LinearProgressIndicator(),
                            ],
                            if (_message != null) ...[
                              const SizedBox(height: 8),
                              Text(
                                _message!,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: _messageIsError
                                      ? AppPalette.orangeInk
                                      : AppPalette.oliveInk,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        const Expanded(
                          child: Text('This week’s students',
                              style: TextStyle(
                                  fontSize: 17, fontWeight: FontWeight.w800)),
                        ),
                        IconButton(
                          tooltip: 'Refresh leaderboard',
                          onPressed: _busy ? null : _refresh,
                          icon: const Icon(Icons.refresh_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (!_isConfigured)
                      const _OfflineLeaderboardNotice()
                    else
                      _LeaderboardList(future: _entries),
                    const SizedBox(height: 12),
                    const Text(
                      'This is a friendly, self-reported leaderboard. XP is '
                      'calculated on each device and is not independently verified.',
                      style:
                          TextStyle(fontSize: 11, color: AppPalette.mutedInk),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );

  String _currentWeekLabel() {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: now.weekday - DateTime.monday));
    final end = start.add(const Duration(days: 6));
    return 'Monday ${start.day} – Sunday ${end.day} ${_monthName(end.month)}';
  }

  String _monthName(int month) => const [
        'January',
        'February',
        'March',
        'April',
        'May',
        'June',
        'July',
        'August',
        'September',
        'October',
        'November',
        'December',
      ][month - 1];
}

class _EmailAuthInput {
  const _EmailAuthInput({
    required this.email,
    required this.password,
    required this.createAccount,
  });

  final String email;
  final String password;
  final bool createAccount;
}

class _EmailAuthDialog extends StatefulWidget {
  const _EmailAuthDialog();

  @override
  State<_EmailAuthDialog> createState() => _EmailAuthDialogState();
}

class _EmailAuthDialogState extends State<_EmailAuthDialog> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _createAccount = true;
  bool _obscurePassword = true;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submit() {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (!email.contains('@')) {
      setState(() => _error = 'Enter a valid email address.');
      return;
    }
    if (password.length < 6) {
      setState(() => _error = 'Password must be at least 6 characters.');
      return;
    }
    Navigator.of(context).pop(
      _EmailAuthInput(
        email: email,
        password: password,
        createAccount: _createAccount,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(
          _createAccount ? 'Create email account' : 'Sign in with email',
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Your email is used only for Firebase authentication. It is not shown on the leaderboard.',
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(
                  labelText: 'Email',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                autofillHints: const [AutofillHints.password],
                decoration: InputDecoration(
                  labelText: 'Password',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    tooltip:
                        _obscurePassword ? 'Show password' : 'Hide password',
                    onPressed: () => setState(
                      () => _obscurePassword = !_obscurePassword,
                    ),
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _createAccount,
                onChanged: (value) => setState(
                  () => _createAccount = value ?? true,
                ),
                title: const Text('Create a new account'),
                subtitle: const Text(
                  'Turn this off to sign in to an existing account.',
                ),
                controlAffinity: ListTileControlAffinity.leading,
              ),
              if (_error != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: _submit,
            child: Text(_createAccount ? 'Create account' : 'Sign in'),
          ),
        ],
      );
}

class _LeaderboardIntro extends StatelessWidget {
  const _LeaderboardIntro({required this.weekLabel});

  final String weekLabel;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(
            colors: [AppPalette.deepBlue, AppPalette.deepBlueAlt],
          ),
        ),
        child: Row(
          children: [
            const CircleAvatar(
              backgroundColor: AppPalette.orangeTint,
              child:
                  Icon(Icons.emoji_events_rounded, color: AppPalette.orangeInk),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('One week. One fresh chance.',
                      style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 16)),
                  const SizedBox(height: 4),
                  Text(weekLabel,
                      style: const TextStyle(
                          color: AppPalette.orangeTint, fontSize: 12)),
                ],
              ),
            ),
          ],
        ),
      );
}

class _PrivacyNotice extends StatelessWidget {
  const _PrivacyNotice({required this.configured, required this.optedIn});

  final bool configured;
  final bool optedIn;

  @override
  Widget build(BuildContext context) => Card(
        color: AppPalette.oliveTint,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.lock_outline_rounded,
                  color: AppPalette.oliveInk),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  configured
                      ? optedIn
                          ? 'You opted in. The shared entry contains only your nickname, this week’s XP and your current streak. You can remove it below.'
                          : 'Joining is optional. You can browse anonymously, or join with Google or email. Your email is private and your scores are not shared unless you join.'
                      : 'Online participation is not active in this build. Your study progress remains on this device.',
                  style: const TextStyle(fontSize: 12, height: 1.35),
                ),
              ),
            ],
          ),
        ),
      );
}

class _FirebaseSetupCard extends StatelessWidget {
  const _FirebaseSetupCard();

  @override
  Widget build(BuildContext context) => const Card(
        color: AppPalette.orangeTint,
        child: Padding(
          padding: EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Firebase setup required',
                  style: TextStyle(fontWeight: FontWeight.w800)),
              SizedBox(height: 6),
              Text(
                'This app build has no Firebase project values yet. Add the four '
                'FIREBASE_* build values and deploy the included Firestore rules '
                'and index to enable online rankings.',
                style: TextStyle(fontSize: 12, height: 1.35),
              ),
            ],
          ),
        ),
      );
}

class _OfflineLeaderboardNotice extends StatelessWidget {
  const _OfflineLeaderboardNotice();

  @override
  Widget build(BuildContext context) => const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Row(
            children: [
              Icon(Icons.cloud_off_rounded, color: AppPalette.mutedInk),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'No online scores are loaded. Configure Firebase to see real student standings; PrepAhead does not invent sample rankings.',
                  style: TextStyle(fontSize: 12, height: 1.35),
                ),
              ),
            ],
          ),
        ),
      );
}

class _LeaderboardList extends StatelessWidget {
  const _LeaderboardList({required this.future});

  final Future<List<LeaderboardEntry>>? future;

  @override
  Widget build(BuildContext context) {
    if (future == null) {
      return const _OfflineLeaderboardNotice();
    }
    return FutureBuilder<List<LeaderboardEntry>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(
                'Could not load scores. Check that Anonymous Authentication and Firestore are enabled and the supplied rules are deployed.',
                style: TextStyle(fontSize: 12, height: 1.35),
              ),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Padding(
            padding: EdgeInsets.all(20),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final entries = snapshot.data!;
        if (entries.isEmpty) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(18),
              child: Text(
                'No students have joined this week yet. Opt in to set the first score.',
                style: TextStyle(color: AppPalette.mutedInk),
              ),
            ),
          );
        }
        return Column(
          children: [
            for (var index = 0; index < entries.length; index++) ...[
              _LeaderboardRow(rank: index + 1, entry: entries[index]),
              if (index != entries.length - 1) const SizedBox(height: 8),
            ],
          ],
        );
      },
    );
  }
}

class _LeaderboardRow extends StatelessWidget {
  const _LeaderboardRow({required this.rank, required this.entry});

  final int rank;
  final LeaderboardEntry entry;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor:
                    rank == 1 ? AppPalette.orangeTint : AppPalette.surface,
                child: Text(
                  '$rank',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(entry.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 3),
                    Text(
                      entry.currentStreak == 1
                          ? '1-day study streak'
                          : '${entry.currentStreak}-day study streak',
                      style: const TextStyle(
                          fontSize: 11, color: AppPalette.mutedInk),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text('${entry.weeklyXp} XP',
                  style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppPalette.orangeInk)),
            ],
          ),
        ),
      );
}
