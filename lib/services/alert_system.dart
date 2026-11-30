import 'dart:async';

import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import '../models/enums.dart';
import '../store/session_store.dart';
import '../utils/phone_utils.dart';
import 'alert_platform.dart';

/// Asks the user (in the UI) whether to proceed to the OS permission dialog.
typedef RationaleCallback = Future<bool> Function(String title, String message);

/// Vibration pattern while DANGER lasts (wait, buzz, wait, buzz, ...).
const List<int> kDangerVibrationPattern = [0, 500, 200, 500, 200, 500];

/// Port of `src/hooks/useAlertSystem.ts` — escalating alerts:
///
/// * **WARNING** → haptic + 300 ms vibration (rate-limited to once per 1.5 s).
/// * **DANGER** → looping alarm + repeating vibration + error haptic, with the
///   device media volume boosted to 80% (restored afterwards).
///   * after **> 10 s** of continuous DANGER → SMS to every emergency contact
///   * after **> 20 s** → call the SOS number
/// * **SAFE** → stops everything.
///
/// Silenced entirely while muted or snoozed. All side effects go through an
/// [AlertPlatform]; this class only decides *what* to do and *when*.
class AlertSystem {
  AlertSystem({
    required this._store,
    AlertPlatform? platform,
    int Function()? clock,
    this.requestRationale,
  })  : _platform = platform ?? AlertPlatform(),
        _now = clock ?? _systemNow;

  static const Duration snoozeDuration = Duration(minutes: 5);
  static const int warningMinGapMs = 1500;
  static const int smsAfterMs = 10000;
  static const int callAfterMs = 20000;
  static const double alarmMediaVolume = 0.8;

  static int _systemNow() => DateTime.now().millisecondsSinceEpoch;

  final SessionStore _store;
  final AlertPlatform _platform;
  final int Function() _now;

  /// Optional UI hook shown before re-requesting a previously denied permission.
  final RationaleCallback? requestRationale;

  bool _dangerActive = false;
  int _lastWarningAt = 0;
  int? _dangerStartedAt;
  bool _emergencySent = false;
  bool _callPlaced = false;

  /// Checks the 10 s / 20 s escalation once a second while DANGER is active, so
  /// the SMS and the call fire on time even when no camera frame arrives (the
  /// face is lost while the eyes are closed or the head drops).
  Timer? _escalationTimer;

  /// Device media volume before we boosted it for the alarm (to restore later).
  double? _prevVolume;

  AlertSound? _preparedSound;
  bool _wasMuted = false;
  List<String> _askedContacts = const [];
  String _askedSos = '';
  bool _disposed = false;

  /// True while the DANGER alarm is running (exposed for tests).
  bool get isDangerActive => _dangerActive;

  // ---- Lifecycle --------------------------------------------------------------

  /// Configures audio, loads the alarm for the chosen sound, starts watching
  /// settings changes and asks for the SMS / call permissions up front (you
  /// can't prompt an unresponsive driver at the moment they're needed).
  Future<void> init() async {
    _wasMuted = _store.isMuted;
    try {
      await _platform.configureAudio();
    } catch (e) {
      _warn('audio mode', e);
    }
    await _syncSound();
    _store.addListener(_onStoreChanged);
    await _askPermissionsUpFront();
  }

  Future<void> dispose() async {
    _disposed = true;
    _store.removeListener(_onStoreChanged);
    await _stop();
    try {
      await _platform.dispose();
    } catch (_) {
      // best effort
    }
  }

  void _onStoreChanged() {
    if (_disposed) {
      return;
    }
    // (Re)create the looping player whenever the chosen sound changes.
    if (_store.settings.alertSound != _preparedSound) {
      unawaited(_syncSound());
    }
    // Muting stops the sound / vibration right away, but not the escalation.
    final muted = _store.isMuted;
    if (muted && !_wasMuted) {
      unawaited(_silenceOutput());
    }
    _wasMuted = muted;
    // Re-ask for permissions when the contacts / SOS number change.
    final s = _store.settings;
    if (!listEquals(s.emergencyContacts, _askedContacts) ||
        s.sosNumber != _askedSos) {
      unawaited(_askPermissionsUpFront());
    }
  }

  Future<void> _syncSound() async {
    final sound = _store.settings.alertSound;
    _preparedSound = sound;
    try {
      await _platform.prepareAlarm(sound);
    } catch (e) {
      _warn('sound load', e);
    }
  }

  // ---- Public controls ----------------------------------------------------------

  /// Reacts to the current alert level. Call it for every analysed frame.
  void triggerAlert(AlertLevel level) {
    if (_store.isSnoozed) {
      return;
    }
    // Mute only silences the sound and vibration. The emergency escalation
    // (SMS after 10 s, call after 20 s) must still happen: a muted phone is
    // exactly when the driver can't hear the alarm.
    final muted = _store.isMuted;

    if (level == AlertLevel.warning) {
      if (muted) {
        return;
      }
      final now = _now();
      if (now - _lastWarningAt < warningMinGapMs) {
        return;
      }
      _lastWarningAt = now;
      _safely(_platform.hapticWarning());
      _safely(_platform.vibrate(300));
      return;
    }

    if (level == AlertLevel.danger) {
      if (!_dangerActive) {
        _dangerActive = true;
        _dangerStartedAt = _now();
        _escalationTimer?.cancel();
        _escalationTimer = Timer.periodic(
          const Duration(seconds: 1),
          (_) => _escalate(),
        );
        if (!muted) {
          _safely(_platform.startAlarm());
          // Boost the device media volume so the alarm is actually heard,
          // remembering the previous level to restore it on stop.
          unawaited(_boostVolume());
          _safely(_platform.vibrateRepeating(kDangerVibrationPattern));
          _safely(_platform.hapticError());
        }
      }
      _escalate();
      return;
    }

    // SAFE. (A drop from DANGER to WARNING deliberately keeps the alarm going
    // until the driver is fully back to SAFE, same as the RN app.)
    if (_dangerActive) {
      unawaited(_stop());
    }
  }

  /// 10 s of DANGER: text every emergency contact. 20 s: auto-call the SOS
  /// number. Runs on every DANGER frame and on the once-a-second timer.
  void _escalate() {
    final startedAt = _dangerStartedAt;
    if (!_dangerActive ||
        startedAt == null ||
        _disposed ||
        _store.isSnoozed) {
      return;
    }
    final elapsed = _now() - startedAt;
    if (elapsed > smsAfterMs) {
      unawaited(_sendEmergencySms());
    }
    if (elapsed > callAfterMs) {
      unawaited(_placeSosCall());
    }
  }

  /// Stops the alarm / vibration and resets the escalation state.
  void cancelAlert() => unawaited(_stop());

  /// Silences alerts for [snoozeDuration].
  void snooze() {
    unawaited(_stop());
    _store.snoozeFor(snoozeDuration);
  }

  // ---- Internals ----------------------------------------------------------------

  Future<void> _boostVolume() async {
    try {
      final v = await _platform.getMediaVolume();
      // Don't boost if the danger already ended while we were asking.
      if (v != null && _dangerActive) {
        _prevVolume = v;
        await _platform.setMediaVolume(alarmMediaVolume);
      }
    } catch (_) {
      // Do-Not-Disturb can block volume changes — ignore.
    }
  }

  Future<void> _stop() async {
    // Reset the escalation state first so a new DANGER episode started right
    // away is never mistaken for the previous one.
    _escalationTimer?.cancel();
    _escalationTimer = null;
    _dangerActive = false;
    _dangerStartedAt = null;
    _emergencySent = false;
    _callPlaced = false;
    await _silenceOutput();
  }

  /// Stops the alarm sound and vibration and restores the media volume, without
  /// touching the escalation state (used when the user mutes mid-alarm).
  Future<void> _silenceOutput() async {
    try {
      await _platform.stopAlarm();
    } catch (_) {
      // sound may not yet be loaded
    }
    // Restore the user's media volume to what it was before the alarm.
    final prev = _prevVolume;
    if (prev != null) {
      _prevVolume = null;
      _safely(_platform.setMediaVolume(prev));
    }
    _safely(_platform.cancelVibration());
  }

  Future<void> _sendEmergencySms() async {
    final numbers = _store.settings.emergencyContacts
        .map((n) => sanitizeDialable(n.trim()))
        .where((n) => n.isNotEmpty)
        .toList();
    if (numbers.isEmpty || _emergencySent) {
      return;
    }
    _emergencySent = true;

    // Preferred path (Android): fire the SMS silently to every contact at once
    // so a drowsy / unresponsive driver doesn't have to tap anything.
    if (_platform.directSmsAvailable) {
      try {
        if (await _platform.isPermissionGranted(AlertPermission.sms)) {
          final results = await Future.wait(
            numbers.map(
              (n) => _platform
                  .sendDirectSms(n, AppConfig.emergencyMessage)
                  .catchError((Object _) => false),
            ),
          );
          if (results.any((ok) => ok)) {
            return;
          }
        }
      } catch (e) {
        _warn('direct SMS (falling back)', e);
      }
    }

    // Fallback: open the system composer for all recipients (iOS, or when the
    // permission is denied). Still requires a tap, but better than nothing.
    try {
      await _platform.openSmsComposer(numbers, AppConfig.emergencyMessage);
    } catch (e) {
      _warn('SMS dispatch', e);
    }
  }

  Future<void> _placeSosCall() async {
    final number = sanitizeDialable(_store.settings.sosNumber.trim());
    if (number.isEmpty || _callPlaced) {
      return;
    }
    _callPlaced = true;

    // Preferred (Android): dial the SOS number directly, no tap.
    if (_platform.directCallAvailable) {
      try {
        if (await _platform.isPermissionGranted(AlertPermission.call)) {
          if (await _platform.callNumber(number)) {
            return;
          }
        }
      } catch (e) {
        _warn('direct call (falling back)', e);
      }
    }

    // Fallback: open the dialer pre-filled (needs a tap to actually call).
    _safely(_platform.openDialer(number));
  }

  Future<void> _askPermissionsUpFront() async {
    final s = _store.settings;
    _askedContacts = List.of(s.emergencyContacts);
    _askedSos = s.sosNumber;

    if (s.emergencyContacts.any((n) => n.trim().isNotEmpty) &&
        _platform.directSmsAvailable) {
      await _ask(
        AlertPermission.sms,
        'Auto-send emergency SMS',
        'DriverGuard can automatically text your emergency contacts if you '
            'become unresponsive from fatigue. Allow sending SMS without a tap?',
      );
    }
    if (s.sosNumber.trim().isNotEmpty && _platform.directCallAvailable) {
      await _ask(
        AlertPermission.call,
        'Auto-call SOS number',
        'DriverGuard can automatically call your SOS number if you stay '
            'unresponsive from fatigue. Allow placing calls without a tap?',
      );
    }
  }

  Future<void> _ask(
    AlertPermission permission,
    String title,
    String message,
  ) async {
    try {
      if (await _platform.isPermissionGranted(permission)) {
        return;
      }
      // After a first denial Android only re-prompts if we explain why.
      if (await _platform.shouldShowRationale(permission)) {
        final proceed = await requestRationale?.call(title, message) ?? true;
        if (!proceed) {
          return;
        }
      }
      await _platform.requestPermission(permission);
    } catch (_) {
      // Fallbacks (composer / dialer) still work without the permission.
    }
  }

  /// Fire-and-forget for platform calls that may fail (no vibrator, plugin
  /// missing in tests, ...). Failures must never break the alert flow.
  void _safely(Future<Object?> future) {
    unawaited(future.then<void>((_) {}, onError: (Object _) {}));
  }

  void _warn(String what, Object error) {
    if (kDebugMode) {
      debugPrint('[DriverGuard] $what failed: $error');
    }
  }
}
