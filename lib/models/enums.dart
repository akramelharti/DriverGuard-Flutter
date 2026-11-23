// Enums shared across the app (port of the string-literal unions in
// `src/types/index.ts`). Each enum keeps its original wire string so persisted
// data and the Supabase rows stay identical to the React Native app.

enum AlertLevel {
  safe('SAFE'),
  warning('WARNING'),
  danger('DANGER');

  const AlertLevel(this.wire);
  final String wire;

  static AlertLevel fromWire(String? s) => AlertLevel.values.firstWhere(
        (e) => e.wire == s,
        orElse: () => AlertLevel.safe,
      );
}

enum Sensitivity {
  low('LOW'),
  medium('MEDIUM'),
  high('HIGH');

  const Sensitivity(this.wire);
  final String wire;

  static Sensitivity fromWire(String? s) => Sensitivity.values.firstWhere(
        (e) => e.wire == s,
        orElse: () => Sensitivity.medium,
      );
}

enum AlertSound {
  beep('BEEP'),
  siren('SIREN'),
  chime('CHIME');

  const AlertSound(this.wire);
  final String wire;

  static AlertSound fromWire(String? s) => AlertSound.values.firstWhere(
        (e) => e.wire == s,
        orElse: () => AlertSound.siren,
      );
}

/// `ThemeMode` in the RN app; renamed to avoid clashing with Flutter's own.
enum ThemePreference {
  system('system'),
  light('light'),
  dark('dark');

  const ThemePreference(this.wire);
  final String wire;

  static ThemePreference fromWire(String? s) =>
      ThemePreference.values.firstWhere(
        (e) => e.wire == s,
        orElse: () => ThemePreference.system,
      );
}

enum AppLanguage {
  en('en'),
  fr('fr');

  const AppLanguage(this.wire);
  final String wire;

  static AppLanguage fromWire(String? s) => AppLanguage.values.firstWhere(
        (e) => e.wire == s,
        orElse: () => AppLanguage.en,
      );
}

enum EventType {
  drowsy('DROWSY'),
  fatigue('FATIGUE');

  const EventType(this.wire);
  final String wire;

  static EventType fromWire(String? s) => EventType.values.firstWhere(
        (e) => e.wire == s,
        orElse: () => EventType.drowsy,
      );
}
