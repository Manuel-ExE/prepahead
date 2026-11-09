import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../data/cloud_sync_service.dart';
import '../data/firestore_leaderboard_service.dart';
import '../data/question_pack_service.dart';
import '../data/study_repository.dart';
import '../models/onboarding.dart';
import '../models/student_progress.dart';
import '../models/study_models.dart';
import '../widgets/playful_ui.dart';
import 'onboarding_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.repository,
    required this.service,
  });

  final StudyRepository repository;
  final FirestoreLeaderboardService? service;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late Future<StudentProfile> _profile;
  late Future<List<Map<String, String>>> _accounts;
  late Future<OnboardingPreferences?> _onboarding;
  final _nameController = TextEditingController();
  final _schoolController = TextEditingController();
  bool _saving = false;
  bool _accountBusy = false;
  bool _checkingPacks = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _schoolController.dispose();
    super.dispose();
  }

  void _reload() {
    _profile = widget.repository.loadStudentProfile();
    _accounts = widget.repository.loadSavedAccounts();
    _onboarding = widget.repository.loadOnboardingPreferences();
    _profile.then((profile) {
      if (!mounted) return;
      _nameController.text = profile.name ?? '';
      _schoolController.text = profile.school ?? '';
    });
  }

  Future<void> _saveProfile() async {
    setState(() => _saving = true);
    try {
      await widget.repository.saveStudentProfile(
        StudentProfile(
          name: _nameController.text,
          school: _schoolController.text,
        ),
      );
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Profile saved.')));
      }
    } catch (error) {
      _showError('Could not save your profile: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _editLearningPath(OnboardingPreferences? current) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder:
            (_) => OnboardingScreen(
              initial: current,
              onComplete: (prefs) async {
                await widget.repository.saveOnboardingPreferences(prefs);
                if (mounted) {
                  setState(_reload);
                  Navigator.of(context).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Learning path updated.')),
                  );
                }
              },
            ),
      ),
    );
  }

  Future<void> _checkForNewQuestions() async {
    setState(() => _checkingPacks = true);
    try {
      final service = QuestionPackService(widget.repository);
      final updated = await service.checkAndDownloadLatest();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            updated
                ? 'New questions downloaded and ready offline.'
                : 'You already have the latest question pack.',
          ),
        ),
      );
    } catch (error) {
      _showError(
        'Could not check for updates. You can keep practising offline.\n$error',
      );
    } finally {
      if (mounted) setState(() => _checkingPacks = false);
    }
  }

  Future<Map<String, dynamic>> _prepareAccountChange() async {
    final backup = await widget.repository.exportCloudData();
    try {
      await CloudSyncService().sync(widget.repository);
    } catch (error) {
      debugPrint('Could not upload before account change: $error');
    }
    await widget.repository.clearLocalUserData();
    await widget.service?.signOut();
    return backup;
  }

  Future<void> _restoreAccountData(Map<String, dynamic> backup) async {
    await widget.repository.importCloudData(backup);
    await widget.repository.markCloudDataLocallyRestored();
  }

  Future<void> _addOrSwitchAccount() async {
    final service = widget.service;
    if (service == null) {
      _showError('Firebase is not configured on this device.');
      return;
    }
    setState(() => _accountBusy = true);
    try {
      if (!mounted) return;
      final choice = await showModalBottomSheet<_AuthChoice>(
        context: context,
        builder:
            (context) => SafeArea(
              child: Wrap(
                children: [
                  const ListTile(
                    title: Text('Add or switch account'),
                    subtitle: Text(
                      'You can keep up to two accounts on this device.',
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.g_mobiledata_rounded),
                    title: const Text('Continue with Google'),
                    onTap: () => Navigator.pop(context, _AuthChoice.google),
                  ),
                  ListTile(
                    leading: const Icon(Icons.email_outlined),
                    title: const Text('Continue with email'),
                    onTap: () => Navigator.pop(context, _AuthChoice.email),
                  ),
                ],
              ),
            ),
      );
      if (choice == null) return;
      _EmailAuthInput? input;
      if (choice == _AuthChoice.email) {
        input = await _showEmailDialog();
        if (input == null) return;
      }
      final emailInput = input;

      final backup = await _prepareAccountChange();
      var newAuthenticationSucceeded = false;
      try {
        if (choice == _AuthChoice.google) {
          await service.signInWithGoogle();
        } else {
          if (emailInput!.createAccount) {
            await service.createEmailPasswordAccount(
              email: emailInput.email,
              password: emailInput.password,
            );
          } else {
            await service.signInWithEmailPassword(
              email: emailInput.email,
              password: emailInput.password,
            );
          }
        }
        newAuthenticationSucceeded = true;
        final result = await CloudSyncService().sync(widget.repository);
        if (result == CloudSyncResult.skipped) {
          throw StateError('Authentication did not produce an account.');
        }
      } catch (_) {
        if (newAuthenticationSucceeded) {
          // Do not leave the previous account's local state cleared if the
          // new account authenticates but cloud sync fails. Sign out before
          // restoring so the old local snapshot cannot be associated with the
          // newly authenticated account on a later retry.
          try {
            await service.signOut();
          } catch (_) {
            // Restoring the local snapshot is still safer than losing it.
          }
        }
        await _restoreAccountData(backup);
        rethrow;
      }
      if (mounted) {
        setState(_reload);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Account data is ready on this device.'),
          ),
        );
      }
    } on FirebaseAuthException catch (error) {
      _showError(_friendlyAuthError(error));
    } catch (error) {
      _showError('Could not change account: $error');
    } finally {
      if (mounted) setState(() => _accountBusy = false);
    }
  }

  Future<void> _logout() async {
    final service = widget.service;
    if (service == null) return;
    setState(() => _accountBusy = true);
    try {
      await _prepareAccountChange();
      if (mounted) {
        setState(_reload);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('You are logged out.')));
      }
    } catch (error) {
      _showError('Could not log out: $error');
    } finally {
      if (mounted) setState(() => _accountBusy = false);
    }
  }

  Future<void> _deleteAccount() async {
    final service = widget.service;
    final user = service?.currentUser;
    if (service == null || user == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Delete account?'),
            content: const Text(
              'This permanently deletes your Firebase account, cloud study data, '
              'leaderboard entry, and local study data on this device. You may '
              'be asked to confirm your identity. This cannot be undone.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Delete permanently'),
              ),
            ],
          ),
    );
    if (confirmed != true) return;
    setState(() => _accountBusy = true);
    try {
      final reauthenticated = await _reauthenticateForAccountDeletion(
        service,
        user,
      );
      if (!reauthenticated) return;
      await service.deleteAccount(widget.repository);
      if (mounted) {
        setState(_reload);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Account deleted.')));
      }
    } on FirebaseAuthException catch (error) {
      _showError(
        error.code == 'requires-recent-login'
            ? 'For security, sign in again before deleting this account.'
            : _friendlyAuthError(error),
      );
    } catch (error) {
      _showError('Could not delete account: $error');
    } finally {
      if (mounted) setState(() => _accountBusy = false);
    }
  }

  Future<bool> _reauthenticateForAccountDeletion(
    FirestoreLeaderboardService service,
    User user,
  ) async {
    if (user.isAnonymous) return true;
    final providerIds =
        user.providerData.map((info) => info.providerId).toSet();
    if (providerIds.contains('google.com')) {
      await service.reauthenticateWithGoogle();
      return true;
    }
    if (providerIds.contains('password')) {
      final input = await _showReauthenticationDialog(user.email);
      if (input == null) return false;
      await service.reauthenticateWithEmailPassword(
        email: input.email,
        password: input.password,
      );
    }
    return true;
  }

  Future<_EmailAuthInput?> _showReauthenticationDialog(String? currentEmail) {
    final email = TextEditingController(text: currentEmail ?? '');
    final password = TextEditingController();
    return showDialog<_EmailAuthInput>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Confirm your password'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Enter your password to verify this account before '
                    'deletion.',
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: password,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Password'),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed:
                    () => Navigator.pop(
                      context,
                      _EmailAuthInput(
                        email: email.text.trim(),
                        password: password.text,
                        createAccount: false,
                      ),
                    ),
                child: const Text('Verify and delete'),
              ),
            ],
          ),
    ).whenComplete(() {
      email.dispose();
      password.dispose();
    });
  }

  Future<_EmailAuthInput?> _showEmailDialog() {
    final email = TextEditingController();
    final password = TextEditingController();
    var createAccount = false;
    return showDialog<_EmailAuthInput>(
      context: context,
      builder:
          (context) => StatefulBuilder(
            builder:
                (context, setDialogState) => AlertDialog(
                  title: Text(createAccount ? 'Create account' : 'Sign in'),
                  content: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextField(
                          controller: email,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(labelText: 'Email'),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: password,
                          obscureText: true,
                          decoration: const InputDecoration(
                            labelText: 'Password',
                          ),
                        ),
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: createAccount,
                          onChanged:
                              (value) => setDialogState(
                                () => createAccount = value ?? false,
                              ),
                          title: const Text('Create a new account'),
                        ),
                      ],
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed:
                          () => Navigator.pop(
                            context,
                            _EmailAuthInput(
                              email: email.text.trim(),
                              password: password.text,
                              createAccount: createAccount,
                            ),
                          ),
                      child: Text(createAccount ? 'Create' : 'Sign in'),
                    ),
                  ],
                ),
          ),
    ).whenComplete(() {
      email.dispose();
      password.dispose();
    });
  }

  String _friendlyAuthError(FirebaseAuthException error) => switch (error
      .code) {
    'invalid-email' => 'Enter a valid email address.',
    'invalid-credential' ||
    'wrong-password' ||
    'user-not-found' => 'The email or password is incorrect.',
    'email-already-in-use' => 'That email already has an account.',
    'weak-password' => 'Use a stronger password.',
    _ => error.message ?? 'Authentication failed.',
  };

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.service?.currentUser;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: PlayfulBackground(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            const AnimatedEntrance(
              child: Text(
                'Your profile',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'These details are private and sync with your signed-in account.',
              style: TextStyle(color: AppPalette.mutedInk),
            ),
            const SizedBox(height: 18),
            GlassPanel(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  TextField(
                    controller: _nameController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Your name',
                      prefixIcon: Icon(Icons.person_outline_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _schoolController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'School or preferred school',
                      prefixIcon: Icon(Icons.school_outlined),
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: _saving ? null : _saveProfile,
                    icon: const Icon(Icons.save_outlined),
                    label: Text(_saving ? 'Saving…' : 'Save profile'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            const Text(
              'Learning path',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            const Text(
              'Your department, intended course and JAMB subjects. Change these anytime.',
              style: TextStyle(color: AppPalette.mutedInk),
            ),
            const SizedBox(height: 12),
            FutureBuilder<OnboardingPreferences?>(
              future: _onboarding,
              builder: (context, snapshot) {
                final prefs = snapshot.data;
                return GlassPanel(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (prefs == null) ...[
                        const Text(
                          'No learning path saved yet.',
                          style: TextStyle(color: AppPalette.mutedInk),
                        ),
                      ] else ...[
                        Text(
                          prefs.course,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          prefs.department,
                          style: const TextStyle(color: AppPalette.mutedInk),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          prefs.subjectIds.map(displaySubjectName).join(', '),
                          style: const TextStyle(height: 1.35),
                        ),
                        if (prefs.examYear > 0) ...[
                          const SizedBox(height: 6),
                          Text(
                            'Exam year ${prefs.examYear}',
                            style: const TextStyle(
                              color: AppPalette.mutedInk,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ],
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () => _editLearningPath(prefs),
                        icon: const Icon(Icons.route_rounded),
                        label: Text(
                          prefs == null
                              ? 'Set learning path'
                              : 'Change learning path',
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 28),
            const Text(
              'Question packs',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            const Text(
              'Download newer practice questions when you are online. The app still works fully offline with the questions already on this device.',
              style: TextStyle(color: AppPalette.mutedInk),
            ),
            const SizedBox(height: 12),
            GlassPanel(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OutlinedButton.icon(
                    onPressed: _checkingPacks ? null : _checkForNewQuestions,
                    icon:
                        _checkingPacks
                            ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                            : const Icon(Icons.cloud_download_outlined),
                    label: Text(
                      _checkingPacks ? 'Checking…' : 'Check for new questions',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            const Text(
              'Accounts on this device',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            const Text(
              'Up to two accounts can be kept here. For privacy, passwords are never stored; switching requires signing in again.',
              style: TextStyle(color: AppPalette.mutedInk),
            ),
            const SizedBox(height: 12),
            FutureBuilder<List<Map<String, String>>>(
              future: _accounts,
              builder: (context, snapshot) {
                final accounts = snapshot.data ?? const <Map<String, String>>[];
                return Column(
                  children: [
                    for (final account in accounts)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          child: Icon(
                            account['provider'] == 'Google'
                                ? Icons.g_mobiledata_rounded
                                : Icons.person_outline_rounded,
                          ),
                        ),
                        title: Text(
                          account['email'] ??
                              account['displayName'] ??
                              'Account',
                        ),
                        subtitle: Text(account['provider'] ?? 'Account'),
                        trailing:
                            user?.uid == account['uid']
                                ? const Chip(label: Text('Current'))
                                : TextButton(
                                  onPressed:
                                      _accountBusy ? null : _addOrSwitchAccount,
                                  child: const Text('Switch'),
                                ),
                      ),
                    if (accounts.length < 2)
                      OutlinedButton.icon(
                        onPressed: _accountBusy ? null : _addOrSwitchAccount,
                        icon: const Icon(Icons.person_add_alt_1_rounded),
                        label: const Text('Add or switch account'),
                      ),
                  ],
                );
              },
            ),
            if (user != null) ...[
              const SizedBox(height: 24),
              OutlinedButton.icon(
                onPressed: _accountBusy ? null : _logout,
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Log out'),
              ),
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: _accountBusy ? null : _deleteAccount,
                icon: const Icon(Icons.delete_forever_outlined),
                label: const Text('Delete account and cloud data'),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.red.shade700,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

enum _AuthChoice { google, email }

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
