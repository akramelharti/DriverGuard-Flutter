import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:driverguard/config/app_config.dart';
import 'package:driverguard/models/enums.dart';
import 'package:driverguard/store/session_store.dart';

import '../test_helpers.dart';

Future<SessionStore> storeWith(Map<String, Object> initial, {int Function()? clock}) async {
  SharedPreferences.setMockInitialValues(initial);
  final prefs = await SharedPreferences.getInstance();
  return SessionStore(prefs: prefs, clock: clock)..hydrate();
}

void main() {
  int now = 1000000;
  setUp(() => now = 1000000);

  group('defaults', () {
    test('a fresh store is hydrated with the default state', () async {
      final s = await storeWith({});
      expect(s.hasHydrated, isTrue);
      expect(s.history, isEmpty);
      expect(s.currentSession, isNull);
      expect(s.lastSession, isNull);
      expect(s.isMonitoring, isFalse);
      expect(s.onboardingComplete, isFalse);
      expect(s.settings.sensitivity, Sensitivity.medium);
    });

    test('corrupt persisted data is ignored', () async {
      final s = await storeWith({AppConfig.storageKey: '{not json'});
      expect(s.hasHydrated, isTrue);
      expect(s.history, isEmpty);
    });
  });

  group('sessions', () {
    test('newId looks like the RN ids (base36 time - 6 chars)', () {
      final s = makeStore(clock: () => now);
      expect(s.newId(), matches(RegExp(r'^[0-9a-z]+-[0-9a-z]{6}$')));
      expect(s.newId(), isNot(s.newId()));
    });

    test('startSession creates a running session', () {
      final s = makeStore(clock: () => now);
      s.snoozeFor(const Duration(minutes: 5));
      s.startSession();
      expect(s.currentSession, isNotNull);
      expect(s.currentSession!.startedAt, now);
      expect(s.currentSession!.endedAt, isNull);
      expect(s.isMonitoring, isTrue);
      expect(s.snoozedUntil, isNull, reason: 'starting clears any snooze');
    });

    test('logEvent appends to the current session and is ignored otherwise', () {
      final s = makeStore(clock: () => now);
      s.logEvent(
        timestamp: now,
        type: EventType.drowsy,
        earValue: 0.2,
        perclosValue: 0.1,
        durationMs: 0,
      );
      expect(s.currentSession, isNull);

      s.startSession();
      s.logEvent(
        timestamp: now + 1,
        type: EventType.fatigue,
        earValue: 0.1,
        perclosValue: 0.5,
        durationMs: 0,
      );
      s.logEvent(
        timestamp: now + 2,
        type: EventType.drowsy,
        earValue: 0.2,
        perclosValue: 0.1,
        durationMs: 10,
      );
      final events = s.currentSession!.events;
      expect(events.map((e) => e.type), [EventType.fatigue, EventType.drowsy]);
      expect(events[0].id, isNot(events[1].id));
    });

    test('endSession moves the session to the front of history', () {
      final s = makeStore(clock: () => now);
      s.startSession();
      now += 90000;
      s.endSession(
        averageBlinkRate: 14.2,
        averageEar: 0.31,
        maxPerclos: 0.2,
        riskScore: 55,
      );
      expect(s.currentSession, isNull);
      expect(s.isMonitoring, isFalse);
      final done = s.lastSession!;
      expect(done.durationMs, 90000);
      expect(done.endedAt, now);
      expect(done.averageBlinkRate, 14.2);
      expect(done.riskScore, 55);
    });

    test('endSession without a session only clears the monitoring flag', () {
      final s = makeStore(clock: () => now);
      s.setMonitoring(true);
      s.endSession(
        averageBlinkRate: 0,
        averageEar: 0,
        maxPerclos: 0,
        riskScore: 0,
      );
      expect(s.isMonitoring, isFalse);
      expect(s.history, isEmpty);
    });

    test('history keeps only the 50 most recent sessions', () {
      final s = makeStore(clock: () => now);
      for (var i = 0; i < 55; i++) {
        s.startSession();
        now += 1000;
        s.endSession(
          averageBlinkRate: 0,
          averageEar: 0,
          maxPerclos: 0,
          riskScore: i,
        );
      }
      expect(s.history.length, 50);
      expect(s.history.first.riskScore, 54, reason: 'newest first');
      expect(s.history.last.riskScore, 5, reason: 'oldest 5 dropped');
    });

    test('clearHistory empties it', () {
      final s = makeStore(clock: () => now);
      s.startSession();
      s.endSession(averageBlinkRate: 0, averageEar: 0, maxPerclos: 0, riskScore: 1);
      s.clearHistory();
      expect(s.history, isEmpty);
    });
  });

  group('snooze / mute', () {
    test('snooze expires with the clock', () {
      final s = makeStore(clock: () => now);
      expect(s.isSnoozed, isFalse);
      s.snoozeFor(const Duration(minutes: 5));
      expect(s.isSnoozed, isTrue);
      now += 5 * 60 * 1000 - 1;
      expect(s.isSnoozed, isTrue);
      now += 2;
      expect(s.isSnoozed, isFalse);
      s.snoozeFor(const Duration(minutes: 1));
      s.clearSnooze();
      expect(s.isSnoozed, isFalse);
    });

    test('the Settings mute switch drives the runtime mute flag', () {
      final s = makeStore();
      expect(s.isMuted, isFalse);
      s.updateSettings((x) => x.copyWith(mute: true));
      expect(s.isMuted, isTrue);
      s.updateSettings((x) => x.copyWith(mute: false));
      expect(s.isMuted, isFalse);
    });

    test('the Monitor mute button does not touch the persisted setting', () {
      final s = makeStore();
      s.setMuted(true);
      expect(s.isMuted, isTrue);
      expect(s.settings.mute, isFalse);
    });

    test('other settings changes leave isMuted alone', () {
      final s = makeStore();
      s.setMuted(true);
      s.updateSettings((x) => x.copyWith(theme: ThemePreference.dark));
      expect(s.isMuted, isTrue);
    });
  });

  group('persistence', () {
    test('writes the same envelope as zustand persist (state + version 5)', () async {
      final s = await storeWith({}, clock: () => now);
      s.setOnboardingComplete(true);
      s.updateSettings((x) => x.copyWith(theme: ThemePreference.dark));

      final prefs = await SharedPreferences.getInstance();
      final decoded = jsonDecode(prefs.getString(AppConfig.storageKey)!) as Map;
      expect(decoded['version'], 5);
      final state = decoded['state'] as Map;
      expect(state.keys.toSet(), {'history', 'settings', 'onboardingComplete'});
      expect(state['onboardingComplete'], true);
      expect((state['settings'] as Map)['theme'], 'dark');
    });

    test('a new store restores history, settings and onboarding', () async {
      final a = await storeWith({}, clock: () => now);
      a.setOnboardingComplete(true);
      a.updateSettings((x) => x.copyWith(
            sensitivity: Sensitivity.high,
            emergencyContacts: ['+212600000001'],
            mute: true,
          ));
      a.startSession();
      a.logEvent(
        timestamp: now,
        type: EventType.fatigue,
        earValue: 0.1,
        perclosValue: 0.4,
        durationMs: 0,
      );
      now += 5000;
      a.endSession(
        averageBlinkRate: 12,
        averageEar: 0.3,
        maxPerclos: 0.4,
        riskScore: 66,
      );

      final prefs = await SharedPreferences.getInstance();
      final b = SessionStore(prefs: prefs)..hydrate();
      expect(b.onboardingComplete, isTrue);
      expect(b.settings.sensitivity, Sensitivity.high);
      expect(b.settings.emergencyContacts, ['+212600000001']);
      expect(b.history.single.riskScore, 66);
      expect(b.history.single.events.single.type, EventType.fatigue);
      expect(b.isMuted, isTrue, reason: 'runtime mute starts from settings.mute');
      expect(b.currentSession, isNull, reason: 'running sessions are not persisted');
    });

    test('loads a legacy (pre-v5) payload and fills the new fields', () async {
      final legacy = jsonEncode({
        'state': {
          'history': [],
          'onboardingComplete': true,
          'settings': {
            'sensitivity': 'LOW',
            'alertSound': 'BEEP',
            'autoStartOnCharging': false,
            'emergencyContact': '+212600000042', // v1 single contact
            'mute': false,
            'facePlusPlusApiKey': 'old-key', // removed in v3
          },
        },
        'version': 1,
      });
      final s = await storeWith({AppConfig.storageKey: legacy});
      expect(s.settings.sensitivity, Sensitivity.low);
      expect(s.settings.emergencyContacts, ['+212600000042']);
      expect(s.settings.sosNumber, '19');
      expect(s.settings.theme, ThemePreference.system);
      expect(s.settings.language, AppLanguage.en);
      expect(s.settings.reminderMinutes, 0);
      expect(s.onboardingComplete, isTrue);
    });
  });

  group('notifications', () {
    test('mergeRemoteSettings applies a partial cloud patch', () {
      final s = makeStore();
      s.updateSettings((x) => x.copyWith(sensitivity: Sensitivity.low));
      var notified = 0;
      s.addListener(() => notified++);
      s.mergeRemoteSettings({'theme': 'light', 'reminderMinutes': 120});
      expect(s.settings.theme, ThemePreference.light);
      expect(s.settings.reminderMinutes, 120);
      expect(s.settings.sensitivity, Sensitivity.low);
      expect(notified, 1);
    });

    test('settings / history are replaced (not mutated) so identity detects change', () {
      final s = makeStore(clock: () => now);
      final before = s.settings;
      s.updateSettings((x) => x.copyWith(mute: true));
      expect(identical(before, s.settings), isFalse);

      final h0 = s.history;
      s.startSession();
      s.endSession(averageBlinkRate: 0, averageEar: 0, maxPerclos: 0, riskScore: 0);
      expect(identical(h0, s.history), isFalse);
    });
  });
}
