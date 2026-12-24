/// Compile-time policy for network-backed features.
///
/// PrepAhead ships as a fully offline app. Online sign-in, cloud sync and the
/// leaderboard are disabled unless a build opts in with
/// `--dart-define=PREPAHEAD_ONLINE_ENABLED=true`.
///
/// The implementations of those features are intentionally kept behind this
/// flag rather than deleted, so the online experience can be restored later
/// without rewriting it. Because the default is `false`, a normal build makes
/// no Firebase, Firestore or HTTP calls at startup.
abstract final class AppFeatures {
  const AppFeatures._();

  /// Whether network-backed features (online sign-in, cloud sync, leaderboard,
  /// remote question-pack download) are enabled.
  ///
  /// The default is `false`: a store build must work in airplane mode and must
  /// not make any network request during startup.
  static const bool online = bool.fromEnvironment('PREPAHEAD_ONLINE_ENABLED');
}
