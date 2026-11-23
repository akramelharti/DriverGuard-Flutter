import 'enums.dart';

/// User preferences (port of `AppSettings` in `src/types/index.ts` plus the
/// defaults / `migrate()` logic from `src/store/sessionStore.ts`).
class AppSettings {
  const AppSettings({
    this.sensitivity = Sensitivity.medium,
    this.alertSound = AlertSound.siren,
    this.autoStartOnCharging = false,
    this.emergencyContacts = const [],
    this.sosNumber = defaultSosNumber,
    this.mute = false,
    this.theme = ThemePreference.system,
    this.language = AppLanguage.en,
    this.reminderMinutes = 0,
  });

  /// Morocco police — the RN default.
  static const String defaultSosNumber = '19';

  final Sensitivity sensitivity;
  final AlertSound alertSound;
  final bool autoStartOnCharging;

  /// Up to 3 numbers texted simultaneously when fatigue is sustained.
  final List<String> emergencyContacts;

  /// Number auto-called if the DANGER state persists (default: 19).
  final String sosNumber;
  final bool mute;
  final ThemePreference theme;
  final AppLanguage language;

  /// Recurring reminder interval in minutes; 0 = off.
  final int reminderMinutes;

  AppSettings copyWith({
    Sensitivity? sensitivity,
    AlertSound? alertSound,
    bool? autoStartOnCharging,
    List<String>? emergencyContacts,
    String? sosNumber,
    bool? mute,
    ThemePreference? theme,
    AppLanguage? language,
    int? reminderMinutes,
  }) =>
      AppSettings(
        sensitivity: sensitivity ?? this.sensitivity,
        alertSound: alertSound ?? this.alertSound,
        autoStartOnCharging: autoStartOnCharging ?? this.autoStartOnCharging,
        emergencyContacts: emergencyContacts ?? this.emergencyContacts,
        sosNumber: sosNumber ?? this.sosNumber,
        mute: mute ?? this.mute,
        theme: theme ?? this.theme,
        language: language ?? this.language,
        reminderMinutes: reminderMinutes ?? this.reminderMinutes,
      );

  /// Same keys / values as the React Native app, so the `user_settings.settings`
  /// JSON in Supabase is interchangeable between both apps.
  Map<String, dynamic> toJson() => {
        'sensitivity': sensitivity.wire,
        'alertSound': alertSound.wire,
        'autoStartOnCharging': autoStartOnCharging,
        'emergencyContacts': emergencyContacts,
        'sosNumber': sosNumber,
        'mute': mute,
        'theme': theme.wire,
        'language': language.wire,
        'reminderMinutes': reminderMinutes,
      };

  /// Tolerant parser. Fills every missing / malformed field with its default,
  /// which also covers the old-schema migrations the RN store performed:
  /// * v2: single `emergencyContact` -> `emergencyContacts[]`, default SOS 19
  /// * v4: `theme` / `language` default to `system` / `en`
  /// * v5: `reminderMinutes` defaults to 0
  /// * v3: the removed Face++ keys are simply ignored.
  factory AppSettings.fromJson(Map<String, dynamic>? j) {
    if (j == null) {
      return const AppSettings();
    }
    final contactsRaw = j['emergencyContacts'];
    final List<String> contacts;
    if (contactsRaw is List) {
      contacts = contactsRaw.map((e) => e.toString()).toList();
    } else {
      final legacy = j['emergencyContact'];
      contacts = (legacy is String && legacy.isNotEmpty) ? [legacy] : const [];
    }
    final sos = j['sosNumber'];
    // Persisted / cloud data may be malformed: a value of the wrong type is
    // treated like a missing one (the RN `migrate()` used `typeof` checks).
    String? str(Object? v) => v is String ? v : null;
    return AppSettings(
      sensitivity: Sensitivity.fromWire(str(j['sensitivity'])),
      alertSound: AlertSound.fromWire(str(j['alertSound'])),
      autoStartOnCharging: j['autoStartOnCharging'] == true,
      emergencyContacts: contacts,
      sosNumber: (sos is String && sos.isNotEmpty) ? sos : defaultSosNumber,
      mute: j['mute'] == true,
      theme: ThemePreference.fromWire(str(j['theme'])),
      language: AppLanguage.fromWire(str(j['language'])),
      reminderMinutes:
          j['reminderMinutes'] is num ? (j['reminderMinutes'] as num).toInt() : 0,
    );
  }

  /// Overlay a (possibly partial) JSON patch coming from the cloud on top of
  /// these settings — port of `updateSettings(data.settings)` in `sync.ts`.
  AppSettings mergedWithJson(Map<String, dynamic> patch) =>
      AppSettings.fromJson({...toJson(), ...patch});
}
