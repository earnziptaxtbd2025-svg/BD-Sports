/// Build-time configuration, injected with `--dart-define`.
///
/// Example:
/// flutter run --dart-define=SUPABASE_URL=https://xyz.supabase.co \
///             --dart-define=SUPABASE_ANON_KEY=your-anon-key
class Env {
  const Env._();

  /// Working name. Change this in one place when the final name is chosen.
  static const String appName = 'BD Sports';

  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabaseAnonKey =
      String.fromEnvironment('SUPABASE_ANON_KEY');

  /// Address of the public web pages, for example https://sports.example.com
  /// Set it with --dart-define=PUBLIC_BASE_URL=... (see docs/PUBLIC_PAGES.md).
  static const String publicBaseUrl = String.fromEnvironment('PUBLIC_BASE_URL');

  /// Shows developer-only screens (role tester). Off by default.
  static const bool devToolsEnabled = bool.fromEnvironment('DEV_TOOLS');

  /// true when the build has a Google Maps key, so the map can be shown inside the
  /// app (see docs/LOCATION.md). Set by the build, not by hand.
  static const bool mapsEnabled = bool.fromEnvironment('MAPS_ENABLED');

  /// Address of the Step 1.12 knockout server, for example https://api.example.com/api.
  /// Empty means the bracket screens say the service is not connected.
  static const String knockoutApiBase = String.fromEnvironment('KNOCKOUT_API_BASE');

  /// Address of the Step 1.13 notification server. Empty means not connected.
  static const String notificationsApiBase =
      String.fromEnvironment('NOTIFICATIONS_API_BASE');

  static bool get isSupabaseConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}
