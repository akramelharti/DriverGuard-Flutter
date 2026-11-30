import 'package:flutter_test/flutter_test.dart';

import 'package:driverguard/config/app_config.dart';
import 'package:driverguard/models/enums.dart';
import 'package:driverguard/services/alert_platform.dart';
import 'package:driverguard/services/alert_system.dart';
import 'package:driverguard/store/session_store.dart';

import '../test_helpers.dart';

/// Records every side effect instead of touching audio / SMS / phone hardware.
class FakePlatform extends AlertPlatform {
  FakePlatform() : super();

  final List<String> log = [];
  double? mediaVolume = 0.5;
  bool smsAvailable = true;
  bool callAvailable = true;
  bool smsPermission = true;
  bool callPermission = true;
  bool directSmsSucceeds = true;
  bool directCallSucceeds = true;
  final Map<AlertPermission, bool> rationale = {};
  final List<AlertPermission> requested = [];

  @override
  bool get directSmsAvailable => smsAvailable;
  @override
  bool get directCallAvailable => callAvailable;

  int count(String prefix) => log.where((e) => e.startsWith(prefix)).length;

  @override
  Future<void> configureAudio() async => log.add('configureAudio');
  @override
  Future<void> prepareAlarm(AlertSound sound) async => log.add('prepare:${sound.wire}');
  @override
  Future<void> startAlarm() async => log.add('startAlarm');
  @override
  Future<void> stopAlarm() async => log.add('stopAlarm');
  @override
  Future<void> vibrate(int milliseconds) async => log.add('vibrate:$milliseconds');
  @override
  Future<void> vibrateRepeating(List<int> pattern) async => log.add('vibrateRepeating');
  @override
  Future<void> cancelVibration() async => log.add('cancelVibration');
  @override
  Future<void> hapticWarning() async => log.add('hapticWarning');
  @override
  Future<void> hapticError() async => log.add('hapticError');
  @override
  Future<double?> getMediaVolume() async => mediaVolume;
  @override
  Future<void> setMediaVolume(double fraction) async => log.add('volume:$fraction');
  @override
  Future<bool> isPermissionGranted(AlertPermission p) async =>
      p == AlertPermission.sms ? smsPermission : callPermission;
  @override
  Future<bool> shouldShowRationale(AlertPermission p) async => rationale[p] ?? false;
  @override
  Future<void> requestPermission(AlertPermission p) async {
    requested.add(p);
    log.add('request:${p.name}');
  }

  @override
  Future<bool> sendDirectSms(String phone, String message) async {
    log.add('sms:$phone');
    return directSmsSucceeds;
  }

  @override
  Future<bool> callNumber(String phone) async {
    log.add('call:$phone');
    return directCallSucceeds;
  }

  @override
  Future<bool> openSmsComposer(List<String> numbers, String message) async {
    log.add('composer:${numbers.join(",")}');
    return true;
  }

  @override
  Future<bool> openDialer(String number) async {
    log.add('dialer:$number');
    return true;
  }

  @override
  Future<void> dispose() async => log.add('dispose');
}

void main() {
  late int now;
  late SessionStore store;
  late FakePlatform platform;
  late AlertSystem alerts;

  setUp(() {
    now = 1000000;
    store = makeStore(clock: () => now);
    store.updateSettings((s) => s.copyWith(
          emergencyContacts: ['+212600000001', ' +212 600 000002 '],
          sosNumber: '19',
        ));
    platform = FakePlatform();
    alerts = AlertSystem(store: store, platform: platform, clock: () => now);
  });

  tearDown(() => alerts.dispose());

  /// Lets the fire-and-forget futures inside the alert system complete.
  Future<void> settle() => pumpEventQueue();

  group('WARNING', () {
    test('gives a haptic + 300 ms vibration, rate-limited to once per 1.5 s', () async {
      alerts.triggerAlert(AlertLevel.warning);
      await settle();
      expect(platform.count('hapticWarning'), 1);
      expect(platform.count('vibrate:300'), 1);
      expect(platform.count('startAlarm'), 0);

      now += 1499;
      alerts.triggerAlert(AlertLevel.warning);
      await settle();
      expect(platform.count('vibrate:300'), 1, reason: 'too soon');

      now += 1;
      alerts.triggerAlert(AlertLevel.warning);
      await settle();
      expect(platform.count('vibrate:300'), 2);
    });
  });

  group('DANGER', () {
    test('starts the looping alarm, vibration and boosts the volume to 80%', () async {
      alerts.triggerAlert(AlertLevel.danger);
      await settle();
      expect(alerts.isDangerActive, isTrue);
      expect(platform.count('startAlarm'), 1);
      expect(platform.count('vibrateRepeating'), 1);
      expect(platform.count('hapticError'), 1);
      expect(platform.log, contains('volume:0.8'));

      alerts.triggerAlert(AlertLevel.danger); // already active: nothing new
      await settle();
      expect(platform.count('startAlarm'), 1);
      expect(platform.count('vibrateRepeating'), 1);
    });

    test('SAFE stops everything and restores the previous volume', () async {
      alerts.triggerAlert(AlertLevel.danger);
      await settle();
      alerts.triggerAlert(AlertLevel.safe);
      await settle();
      expect(alerts.isDangerActive, isFalse);
      expect(platform.count('stopAlarm'), 1);
      expect(platform.count('cancelVibration'), 1);
      expect(platform.log.last, anyOf('cancelVibration', 'volume:0.5'));
      expect(platform.log, contains('volume:0.5'), reason: 'restored');
    });

    test('dropping to WARNING keeps the alarm until SAFE', () async {
      alerts.triggerAlert(AlertLevel.danger);
      await settle();
      now += 2000;
      alerts.triggerAlert(AlertLevel.warning);
      await settle();
      expect(alerts.isDangerActive, isTrue);
      expect(platform.count('stopAlarm'), 0);
    });

    test('SAFE while nothing is active does nothing', () async {
      alerts.triggerAlert(AlertLevel.safe);
      await settle();
      expect(platform.count('stopAlarm'), 0);
    });
  });

  group('emergency escalation', () {
    test('texts every contact only after MORE than 10 s of DANGER, once', () async {
      alerts.triggerAlert(AlertLevel.danger); // t0
      now += 10000; // elapsed == 10 s: not yet
      alerts.triggerAlert(AlertLevel.danger);
      await settle();
      expect(platform.count('sms:'), 0);

      now += 1; // 10.001 s
      alerts.triggerAlert(AlertLevel.danger);
      await settle();
      expect(platform.log, containsAll(['sms:+212600000001', 'sms:+212600000002']));
      expect(platform.count('sms:'), 2);

      now += 3000;
      alerts.triggerAlert(AlertLevel.danger);
      await settle();
      expect(platform.count('sms:'), 2, reason: 'once per danger episode');
    });

    test('calls the SOS number only after MORE than 20 s, once', () async {
      alerts.triggerAlert(AlertLevel.danger);
      now += 20000;
      alerts.triggerAlert(AlertLevel.danger);
      await settle();
      expect(platform.count('call:'), 0);

      now += 1;
      alerts.triggerAlert(AlertLevel.danger);
      alerts.triggerAlert(AlertLevel.danger);
      await settle();
      expect(platform.count('call:19'), 1);
    });

    test('a new danger episode can escalate again after SAFE', () async {
      alerts.triggerAlert(AlertLevel.danger);
      now += 10001;
      alerts.triggerAlert(AlertLevel.danger);
      await settle();
      expect(platform.count('sms:'), 2);

      alerts.triggerAlert(AlertLevel.safe);
      await settle();

      alerts.triggerAlert(AlertLevel.danger);
      now += 10001;
      alerts.triggerAlert(AlertLevel.danger);
      await settle();
      expect(platform.count('sms:'), 4);
    });

    test('contact numbers are sanitised and blanks skipped', () async {
      store.updateSettings((s) => s.copyWith(emergencyContacts: ['  ', '(06) 00-00']));
      alerts.triggerAlert(AlertLevel.danger);
      now += 10001;
      alerts.triggerAlert(AlertLevel.danger);
      await settle();
      expect(platform.log.where((e) => e.startsWith('sms:')), ['sms:060000']);
    });

    test('no contacts -> no SMS', () async {
      store.updateSettings((s) => s.copyWith(emergencyContacts: []));
      alerts.triggerAlert(AlertLevel.danger);
      now += 10001;
      alerts.triggerAlert(AlertLevel.danger);
      await settle();
      expect(platform.count('sms:'), 0);
      expect(platform.count('composer:'), 0);
    });

    test('falls back to the composer when the SMS permission is missing', () async {
      platform.smsPermission = false;
      alerts.triggerAlert(AlertLevel.danger);
      now += 10001;
      alerts.triggerAlert(AlertLevel.danger);
      await settle();
      expect(platform.count('sms:'), 0);
      expect(platform.log, contains('composer:+212600000001,+212600000002'));
    });

    test('falls back to the composer when direct SMS fails for every contact', () async {
      platform.directSmsSucceeds = false;
      alerts.triggerAlert(AlertLevel.danger);
      now += 10001;
      alerts.triggerAlert(AlertLevel.danger);
      await settle();
      expect(platform.count('sms:'), 2);
      expect(platform.count('composer:'), 1);
    });

    test('uses the composer on platforms without direct SMS (iOS)', () async {
      platform.smsAvailable = false;
      alerts.triggerAlert(AlertLevel.danger);
      now += 10001;
      alerts.triggerAlert(AlertLevel.danger);
      await settle();
      expect(platform.count('sms:'), 0);
      expect(platform.count('composer:'), 1);
    });

    test('opens the dialer when the call permission is missing', () async {
      platform.callPermission = false;
      alerts.triggerAlert(AlertLevel.danger);
      now += 20001;
      alerts.triggerAlert(AlertLevel.danger);
      await settle();
      expect(platform.count('call:'), 0);
      expect(platform.log, contains('dialer:19'));
    });

    test('the SMS text is the documented emergency message', () {
      expect(
        AppConfig.emergencyMessage,
        'DriverGuard ALERT: sustained fatigue detected. Please check on the driver.',
      );
    });
  });

  group('mute and snooze', () {
    test('muted: nothing happens', () async {
      store.setMuted(true);
      alerts.triggerAlert(AlertLevel.warning);
      alerts.triggerAlert(AlertLevel.danger);
      await settle();
      expect(platform.count('startAlarm'), 0);
      expect(platform.count('hapticWarning'), 0);
    });

    test('snoozed: nothing happens until the snooze expires', () async {
      alerts.snooze();
      await settle();
      expect(store.isSnoozed, isTrue);

      alerts.triggerAlert(AlertLevel.danger);
      await settle();
      expect(platform.count('startAlarm'), 0);

      now += 5 * 60 * 1000 + 1;
      alerts.triggerAlert(AlertLevel.danger);
      await settle();
      expect(platform.count('startAlarm'), 1);
    });

    test('snooze stops a running alarm', () async {
      alerts.triggerAlert(AlertLevel.danger);
      await settle();
      alerts.snooze();
      await settle();
      expect(alerts.isDangerActive, isFalse);
      expect(platform.count('stopAlarm'), 1);
    });

    test('muting during an alarm silences it but keeps the escalation', () async {
      await alerts.init();
      alerts.triggerAlert(AlertLevel.danger);
      await settle();
      expect(alerts.isDangerActive, isTrue);

      store.setMuted(true);
      await settle();
      expect(platform.count('stopAlarm'), 1, reason: 'sound stops at once');
      expect(alerts.isDangerActive, isTrue, reason: 'escalation continues');

      now += 10001;
      alerts.triggerAlert(AlertLevel.danger);
      await settle();
      expect(platform.count('sms:'), 2, reason: 'SMS still goes out while muted');
    });

    test('muted: no sound, but the SMS (10 s) and the call (20 s) still happen',
        () async {
      store.setMuted(true);
      alerts.triggerAlert(AlertLevel.danger);
      await settle();
      expect(platform.count('startAlarm'), 0);
      expect(platform.count('vibrateRepeating'), 0);

      now += 10001;
      alerts.triggerAlert(AlertLevel.danger);
      await settle();
      expect(platform.count('sms:'), 2);
      expect(platform.count('call:'), 0);

      now += 10000;
      alerts.triggerAlert(AlertLevel.danger);
      await settle();
      expect(platform.count('call:19'), 1);
    });

    test('cancelAlert stops the alarm', () async {
      alerts.triggerAlert(AlertLevel.danger);
      await settle();
      alerts.cancelAlert();
      await settle();
      expect(alerts.isDangerActive, isFalse);
    });
  });

  group('init and settings', () {
    test('configures audio, loads the chosen sound and asks for permissions', () async {
      platform.smsPermission = false;
      platform.callPermission = false;
      await alerts.init();
      expect(platform.log, containsAllInOrder(['configureAudio', 'prepare:SIREN']));
      expect(platform.requested, [AlertPermission.sms, AlertPermission.call]);
    });

    test('does not ask when permissions are already granted', () async {
      await alerts.init();
      expect(platform.requested, isEmpty);
    });

    test('does not ask for SMS permission without contacts, nor for calls without SOS', () async {
      store.updateSettings((s) => s.copyWith(emergencyContacts: [], sosNumber: ' '));
      platform.smsPermission = false;
      platform.callPermission = false;
      await alerts.init();
      expect(platform.requested, isEmpty);
    });

    test('shows the rationale first after a previous denial', () async {
      platform.smsPermission = false;
      platform.rationale[AlertPermission.sms] = true;
      final shown = <String>[];
      final withRationale = AlertSystem(
        store: store,
        platform: platform,
        clock: () => now,
        requestRationale: (title, message) async {
          shown.add(title);
          return false; // user says "Not now"
        },
      );
      await withRationale.init();
      expect(shown, ['Auto-send emergency SMS']);
      expect(platform.requested, isNot(contains(AlertPermission.sms)));
      await withRationale.dispose();
    });

    test('reloads the alarm when the chosen sound changes', () async {
      await alerts.init();
      store.updateSettings((s) => s.copyWith(alertSound: AlertSound.chime));
      await settle();
      expect(platform.log, contains('prepare:CHIME'));
    });

    test('asks again when the emergency contacts change', () async {
      await alerts.init();
      platform.smsPermission = false;
      store.updateSettings((s) => s.copyWith(emergencyContacts: ['+212611111111']));
      await settle();
      expect(platform.requested, contains(AlertPermission.sms));
    });

    test('dispose stops the alarm and releases the player', () async {
      alerts.triggerAlert(AlertLevel.danger);
      await settle();
      await alerts.dispose();
      expect(platform.count('stopAlarm'), 1);
      expect(platform.count('dispose'), 1);
    });
  });

  group('sound volumes', () {
    test('keep the RN tuning, with the out-of-range chime clamped to 1', () {
      expect(soundVolume(AlertSound.beep), 0.2);
      expect(soundVolume(AlertSound.siren), 0.02);
      expect(soundVolume(AlertSound.chime), 1.0);
    });

    test('every sound has a bundled asset', () {
      for (final s in AlertSound.values) {
        expect(kSoundAssets[s], isNotNull);
      }
    });
  });
}
