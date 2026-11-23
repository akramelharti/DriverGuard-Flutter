/// Static app configuration (port of `src/lib/supabase.ts` constants and the
/// version string used in the Settings footer).
class AppConfig {
  AppConfig._();

  static const String appName = 'DriverGuard';
  static const String version = '1.0.0';

  /// Supabase project URL.
  static const String supabaseUrl = 'https://wvjitlpmzgnfbufthabc.supabase.co';

  /// The anon key is public by design — Row-Level Security protects the data,
  /// so it is safe to ship inside the app (same key the React Native app uses).
  static const String supabaseAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Ind2aml0bHBtemduZmJ1ZnRoYWJjIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODAxNDk2MTMsImV4cCI6MjA5NTcyNTYxM30.-esihhU_zoytUycaNa67Twr2mCdO6fOF4etUZ7fph3A';

  /// Key under which the session store is persisted (same as the RN app).
  static const String storageKey = 'driverguard-session-store';

  /// Persisted-state schema version (mirrors zustand `version: 5`).
  static const int storageVersion = 5;

  /// Developer convenience, OFF by default: `flutter run --dart-define=SKIP_AUTH=true`
  /// skips the Supabase login so the camera, alerts and stats can be tried
  /// without a reachable backend. Nothing is synced in this mode.
  static const bool skipAuth = bool.fromEnvironment('SKIP_AUTH');

  /// Message texted to emergency contacts when fatigue is sustained.
  static const String emergencyMessage =
      'DriverGuard ALERT: sustained fatigue detected. Please check on the driver.';

  /// Platform-channel name shared with `MainActivity.kt`.
  static const String nativeChannel = 'com.driverguard.driverguard/native';
}
