import 'package:flutter_test/flutter_test.dart';

import 'package:driverguard/models/app_settings.dart';
import 'package:driverguard/models/drive_session.dart';
import 'package:driverguard/models/drowsiness_event.dart';
import 'package:driverguard/models/enums.dart';

void main() {
  group('enum wire values (kept identical to the RN app)', () {
    test('round-trip', () {
      for (final v in AlertLevel.values) {
        expect(AlertLevel.fromWire(v.wire), v);
      }
      expect(Sensitivity.fromWire('HIGH'), Sensitivity.high);
      expect(AlertSound.fromWire('CHIME'), AlertSound.chime);
      expect(ThemePreference.fromWire('dark'), ThemePreference.dark);
      expect(AppLanguage.fromWire('fr'), AppLanguage.fr);
      expect(EventType.fromWire('FATIGUE'), EventType.fatigue);
    });

    test('unknown values fall back to the defaults', () {
      expect(AlertLevel.fromWire('???'), AlertLevel.safe);
      expect(Sensitivity.fromWire(null), Sensitivity.medium);
      expect(AlertSound.fromWire('x'), AlertSound.siren);
      expect(ThemePreference.fromWire('x'), ThemePreference.system);
      expect(AppLanguage.fromWire('de'), AppLanguage.en);
      expect(EventType.fromWire(null), EventType.drowsy);
    });
  });

  group('DrowsinessEvent / DriveSession JSON', () {
    test('event round-trips with the RN key names', () {
      const e = DrowsinessEvent(
        id: 'e1',
        timestamp: 123,
        type: EventType.fatigue,
        earValue: 0.21,
        perclosValue: 0.33,
        durationMs: 400,
      );
      final json = e.toJson();
      expect(json.keys,
          containsAll(['id', 'timestamp', 'type', 'earValue', 'perclosValue', 'durationMs']));
      expect(json['type'], 'FATIGUE');

      final back = DrowsinessEvent.fromJson(json);
      expect(back.id, 'e1');
      expect(back.type, EventType.fatigue);
      expect(back.earValue, 0.21);
      expect(back.durationMs, 400);
    });

    test('session round-trips, including events and a null endedAt', () {
      final s = DriveSession(
        id: 's',
        startedAt: 10,
        endedAt: null,
        durationMs: 0,
        events: const [
          DrowsinessEvent(
            id: 'e',
            timestamp: 1,
            type: EventType.drowsy,
            earValue: 0.2,
            perclosValue: 0.1,
            durationMs: 5,
          ),
        ],
        averageBlinkRate: 14.5,
        averageEar: 0.3,
        maxPerclos: 0.12,
        riskScore: 42,
      );
      final back = DriveSession.fromJson(s.toJson());
      expect(back.endedAt, isNull);
      expect(back.events.single.type, EventType.drowsy);
      expect(back.averageBlinkRate, 14.5);
      expect(back.riskScore, 42);
    });

    test('tolerates ints where doubles are expected and missing fields', () {
      final s = DriveSession.fromJson({
        'id': 'x',
        'startedAt': 5,
        'averageEar': 1, // int
      });
      expect(s.averageEar, 1.0);
      expect(s.events, isEmpty);
      expect(s.durationMs, 0);
      expect(s.maxPerclos, 0);
    });

    test('copyWith keeps unspecified fields', () {
      final s = DriveSession.fromJson({'id': 'x', 'startedAt': 1, 'riskScore': 7});
      final c = s.copyWith(durationMs: 99);
      expect(c.id, 'x');
      expect(c.riskScore, 7);
      expect(c.durationMs, 99);
    });
  });

  group('AppSettings', () {
    test('defaults match the RN store', () {
      const s = AppSettings();
      expect(s.sensitivity, Sensitivity.medium);
      expect(s.alertSound, AlertSound.siren);
      expect(s.autoStartOnCharging, isFalse);
      expect(s.emergencyContacts, isEmpty);
      expect(s.sosNumber, '19');
      expect(s.mute, isFalse);
      expect(s.theme, ThemePreference.system);
      expect(s.language, AppLanguage.en);
      expect(s.reminderMinutes, 0);
    });

    test('JSON round-trip', () {
      const s = AppSettings(
        sensitivity: Sensitivity.high,
        alertSound: AlertSound.beep,
        autoStartOnCharging: true,
        emergencyContacts: ['+212600000001', '+212600000002'],
        sosNumber: '112',
        mute: true,
        theme: ThemePreference.dark,
        language: AppLanguage.fr,
        reminderMinutes: 30,
      );
      final back = AppSettings.fromJson(s.toJson());
      expect(back.toJson(), s.toJson());
    });

    test('migrates the legacy single emergencyContact', () {
      final s = AppSettings.fromJson({'emergencyContact': '+212600000009'});
      expect(s.emergencyContacts, ['+212600000009']);
      expect(s.sosNumber, '19');
    });

    test('empty / missing sosNumber falls back to 19', () {
      expect(AppSettings.fromJson({'sosNumber': ''}).sosNumber, '19');
      expect(AppSettings.fromJson({'sosNumber': '112'}).sosNumber, '112');
    });

    test('ignores the removed Face++ keys and bad types', () {
      final s = AppSettings.fromJson({
        'facePlusPlusApiKey': 'secret',
        'useFacePlusPlusFallback': true,
        'theme': 5,
        'reminderMinutes': 'soon',
      });
      expect(s.theme, ThemePreference.system);
      expect(s.reminderMinutes, 0);
    });

    test('null JSON gives defaults', () {
      expect(AppSettings.fromJson(null).toJson(), const AppSettings().toJson());
    });

    test('mergedWithJson overlays only the given keys', () {
      const base = AppSettings(sensitivity: Sensitivity.low, reminderMinutes: 60);
      final merged = base.mergedWithJson({'theme': 'light'});
      expect(merged.theme, ThemePreference.light);
      expect(merged.sensitivity, Sensitivity.low);
      expect(merged.reminderMinutes, 60);
    });
  });
}
