import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Compile-time Firebase configuration supplied with `--dart-define` values.
///
/// Required defines: `FIREBASE_API_KEY`, `FIREBASE_APP_ID`,
/// `FIREBASE_PROJECT_ID`, and `FIREBASE_MESSAGING_SENDER_ID`. This class does
/// not initialize Firebase unless [initializeIfConfigured] is explicitly called.
abstract final class FirebaseBackendConfig {
  static const String _apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const String _appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const String _projectId =
      String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const String _messagingSenderId =
      String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');

  /// Whether all required Firebase options were supplied at compile time.
  static bool get isConfigured =>
      _apiKey.trim().isNotEmpty &&
      _appId.trim().isNotEmpty &&
      _projectId.trim().isNotEmpty &&
      _messagingSenderId.trim().isNotEmpty;

  /// Configured options, or `null` when any required define is missing.
  static FirebaseOptions? get options {
    if (!isConfigured) return null;

    return const FirebaseOptions(
      apiKey: _apiKey,
      appId: _appId,
      projectId: _projectId,
      messagingSenderId: _messagingSenderId,
    );
  }

  /// Initializes the default Firebase app only when configuration is present.
  ///
  /// Returns `null` without making Firebase calls when configuration is
  /// missing. If a Firebase app already exists, it returns the default app.
  static Future<FirebaseApp?> initializeIfConfigured() async {
    final configuredOptions = options;
    if (configuredOptions == null) return null;

    final app = Firebase.apps.isNotEmpty
        ? Firebase.app()
        : await Firebase.initializeApp(options: configuredOptions);
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
    );
    return app;
  }
}
