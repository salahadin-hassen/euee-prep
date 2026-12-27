/// Application-wide configuration values.
///
/// Environment-driven values live here (the module's reserved place in the
/// architecture, Milestone 0 amendment). See docs/AI_RULES.md: no speculative
/// features — values are only added when a real consumer exists.
class AppConfig {
  const AppConfig._();

  /// Base URL of the backend serving the published-paper catalog, e.g.
  /// `https://example.vercel.app`.
  ///
  /// Injected at build/run time:
  /// `flutter run --dart-define=API_BASE_URL=https://example.vercel.app`
  ///
  /// Empty when not configured; the catalog fetch fails with a clear error
  /// instead of guessing a URL.
  static const String apiBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// Whether locked content and the payment flow are shown.
  ///
  /// Off for launch: the payment flow has no backend yet, so every paper is
  /// open. Turn on with `--dart-define=PAYMENTS_ENABLED=true` once it does.
  static const bool paymentsEnabled = bool.fromEnvironment('PAYMENTS_ENABLED');

  /// Telegram username that answers students, without the @. Injected at build
  /// time (`--dart-define=SUPPORT_TELEGRAM=name`); the button is hidden when
  /// empty.
  static const String supportTelegram =
      String.fromEnvironment('SUPPORT_TELEGRAM');

  /// Public Telegram channel or group, without the @
  /// (`--dart-define=CHANNEL_TELEGRAM=name`). Hidden when empty.
  static const String channelTelegram =
      String.fromEnvironment('CHANNEL_TELEGRAM');

  /// What "Share the app" sends: the app's Google Play page
  /// (`--dart-define=SHARE_LINK=https://…`). Hidden when empty, as there is
  /// nothing to share before the app is listed.
  static const String shareLink = String.fromEnvironment('SHARE_LINK');

  /// The running app version, compared against each pack's
  /// `minimum_app_version` before and during import.
  static const String currentAppVersion = '1.0.0';
}
