import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../app_palette.dart';
import '../data/firestore_leaderboard_service.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({
    super.key,
    required this.service,
  });

  final FirestoreLeaderboardService service;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _busy = false;
  String? _error;

  Future<void> _run(Future<User> Function() signIn) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await signIn();
    } on FirebaseAuthException catch (error) {
      if (mounted) setState(() => _error = _friendlyError(error));
    } catch (error) {
      if (mounted) setState(() => _error = _friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _emailSignIn() async {
    final input = await _showEmailDialog();
    if (input == null || !mounted) return;
    if (input.createAccount) {
      await _run(() => widget.service.createEmailPasswordAccount(
            email: input.email,
            password: input.password,
          ));
    } else {
      await _run(() => widget.service.signInWithEmailPassword(
            email: input.email,
            password: input.password,
          ));
    }
  }

  Future<_EmailAuthInput?> _showEmailDialog() {
    final email = TextEditingController();
    final password = TextEditingController();
    var createAccount = true;
    return showDialog<_EmailAuthInput>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(createAccount ? 'Create your account' : 'Sign in'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email address',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: password,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Password',
                  prefixIcon: Icon(Icons.lock_outline_rounded),
                ),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: createAccount,
                onChanged: (value) =>
                    setDialogState(() => createAccount = value ?? false),
                title: const Text('Create a new account'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(
                context,
                _EmailAuthInput(
                  email: email.text.trim(),
                  password: password.text,
                  createAccount: createAccount,
                ),
              ),
              child: Text(createAccount ? 'Create account' : 'Sign in'),
            ),
          ],
        ),
      ),
    ).whenComplete(() {
      email.dispose();
      password.dispose();
    });
  }

  String _friendlyError(Object error) {
    if (error is FirebaseAuthException) {
      return switch (error.code) {
        'invalid-email' => 'Enter a valid email address.',
        'invalid-credential' ||
        'wrong-password' ||
        'user-not-found' =>
          'The email or password is incorrect.',
        'email-already-in-use' => 'That email already has an account.',
        'weak-password' => 'Use a stronger password.',
        'network-request-failed' =>
          'Connect to the internet to finish signing in.',
        _ => error.message ?? 'Authentication failed.',
      };
    }
    return error.toString().replaceFirst('Exception: ', '');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 36, 24, 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 70,
                        height: 70,
                        decoration: BoxDecoration(
                          color: AppPalette.blueTint,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: const Icon(
                          Icons.menu_book_rounded,
                          size: 38,
                          color: AppPalette.oliveInk,
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      'Welcome to PrepAhead',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Sign up or continue to keep your study progress safe and available across devices.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppPalette.mutedInk,
                        fontSize: 15,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 28),
                    FilledButton.icon(
                      onPressed: _busy
                          ? null
                          : () => _run(widget.service.signInWithGoogle),
                      icon: const Icon(Icons.g_mobiledata_rounded, size: 28),
                      label: const Text('Continue with Google'),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _emailSignIn,
                      icon: const Icon(Icons.email_outlined),
                      label: const Text('Use email and password'),
                    ),
                    const SizedBox(height: 12),
                    TextButton.icon(
                      onPressed: _busy
                          ? null
                          : () => _run(widget.service.signInAnonymously),
                      icon: const Icon(Icons.person_outline_rounded),
                      label: const Text('Continue anonymously'),
                    ),
                    if (_busy) ...[
                      const SizedBox(height: 22),
                      const Center(child: CircularProgressIndicator()),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 18),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.red.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.red.shade800),
                        ),
                      ),
                    ],
                    const SizedBox(height: 22),
                    const Text(
                      'Anonymous accounts keep data on this device. Link Google or email later in Settings to recover it on another device.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppPalette.mutedInk,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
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
