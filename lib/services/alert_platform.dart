import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:vibration/vibration.dart';

import '../models/enums.dart';
import 'native_bridge.dart';

/// Bundled alarm sounds per profile (asset paths are relative to `assets/`).
/// Short one-shot effects looped for as long as the DANGER state lasts.
const Map<AlertSound, String> kSoundAssets = {
  AlertSound.beep: 'sounds/Beep_Sound.wav',
  AlertSound.siren: 'sounds/Siren_Sound.wav',
  AlertSound.chime: 'sounds/Chime_Sound.mp3',
};

/// Per-sound playback gain, copied verbatim from the RN `SOUND_VOLUMES`.
/// The siren WAV is mastered very hot (RMS ~0.53 of full scale), hence 0.02.
/// The chime value (3) exceeds the 0..1 range players accept, so — exactly as
/// in the RN app, where the player clamped it — it plays at full volume.
const Map<AlertSound, double> kSoundVolumes = {
  AlertSound.beep: 0.2,
  AlertSound.siren: 0.02,
  AlertSound.chime: 3,
};

/// Effective player volume for [sound], clamped to the valid 0..1 range.
double soundVolume(AlertSound sound) =>
    (kSoundVolumes[sound] ?? 1.0).clamp(0.0, 1.0);

/// Runtime permissions the alert escalation needs on Android.
enum AlertPermission { sms, call }

/// Every real-world side effect of the alert system in one injectable place:
/// audio, vibration, haptics, volume, permissions, SMS and calls.
///
/// `AlertSystem` holds only the decision logic, so tests substitute a fake of
/// this class and assert on *what* was triggered and *when*.
class AlertPlatform {
  AlertPlatform({NativeBridge? native}) : native = native ?? NativeBridge();

  final NativeBridge native;

  AudioPlayer? _player;
  AlertSound? _preparedSound;
  Future<void>? _ready;

  // ---- Capabilities -----------------------------------------------------------

  /// Silent SMS is only possible on Android (SmsManager).
  bool get directSmsAvailable => native.isAvailable;

  /// Direct (no-tap) calls are only possible on Android (ACTION_CALL).
  bool get directCallAvailable => native.isAvailable;

  // ---- Audio ------------------------------------------------------------------

  /// `setAudioModeAsync({playsInSilentMode: true, shouldPlayInBackground: false,
  /// interruptionMode: 'duckOthers'})`.
  Future<void> configureAudio() async => AudioPlayer.global.setAudioContext(
        AudioContextConfig(
          focus: AudioContextConfigFocus.duckOthers,
          respectSilence: false,
          stayAwake: false,
        ).build(),
      );

  /// (Re)creates the looping alarm player for [sound].
  Future<void> prepareAlarm(AlertSound sound) {
    if (_player != null && _preparedSound == sound) {
      return _ready ?? Future<void>.value();
    }
    // Chain after any earlier preparation so two quick sound changes can't
    // interleave.
    final previous = _ready ?? Future<void>.value();
    return _ready = previous
        .catchError((Object _) {})
        .then((_) => _loadAlarm(sound));
  }

  Future<void> _loadAlarm(AlertSound sound) async {
    await _disposePlayer();
    final player = AudioPlayer();
    _player = player;
    _preparedSound = sound;
    await player.setReleaseMode(ReleaseMode.loop);
    await player.setVolume(soundVolume(sound));
    await player.setSource(AssetSource(kSoundAssets[sound]!));
  }

  /// Starts the looping alarm. Waits for the asset to finish loading first, so
  /// a DANGER that arrives right after start-up is never silently dropped.
  Future<void> startAlarm() async {
    try {
      await _ready;
    } catch (_) {
      // loading failed — nothing to play
    }
    await _player?.resume();
  }

  Future<void> stopAlarm() async => _player?.stop();

  Future<void> _disposePlayer() async {
    final player = _player;
    _player = null;
    _preparedSound = null;
    if (player != null) {
      try {
        await player.dispose();
      } catch (_) {
        // already released
      }
    }
  }

  // ---- Vibration / haptics ----------------------------------------------------

  Future<void> vibrate(int milliseconds) async =>
      Vibration.vibrate(duration: milliseconds);

  /// Repeats [pattern] (wait, vibrate, wait, ...) until [cancelVibration].
  Future<void> vibrateRepeating(List<int> pattern) async =>
      Vibration.vibrate(pattern: pattern, repeat: 0);

  Future<void> cancelVibration() async => Vibration.cancel();

  /// `Haptics.notificationAsync(Warning)`.
  Future<void> hapticWarning() async => HapticFeedback.mediumImpact();

  /// `Haptics.notificationAsync(Error)`.
  Future<void> hapticError() async => HapticFeedback.heavyImpact();

  // ---- Media volume -----------------------------------------------------------

  Future<double?> getMediaVolume() async => native.getMediaVolume();

  Future<void> setMediaVolume(double fraction) async =>
      native.setMediaVolume(fraction);

  // ---- Permissions ------------------------------------------------------------

  Permission _permission(AlertPermission p) => switch (p) {
        AlertPermission.sms => Permission.sms,
        AlertPermission.call => Permission.phone,
      };

  Future<bool> isPermissionGranted(AlertPermission p) async =>
      (await _permission(p).status).isGranted;

  Future<bool> shouldShowRationale(AlertPermission p) async =>
      _permission(p).shouldShowRequestRationale;

  Future<void> requestPermission(AlertPermission p) async {
    await _permission(p).request();
  }

  // ---- SMS / calls ------------------------------------------------------------

  Future<bool> sendDirectSms(String phone, String message) async =>
      native.sendDirectSms(phone, message);

  Future<bool> callNumber(String phone) async => native.callNumber(phone);

  /// Fallback: open the system composer for all recipients (still needs a tap).
  Future<bool> openSmsComposer(List<String> numbers, String message) async {
    final uri = Uri.parse(
      'sms:${numbers.join(',')}?body=${Uri.encodeComponent(message)}',
    );
    if (!await canLaunchUrl(uri)) {
      return false;
    }
    return launchUrl(uri);
  }

  /// Fallback: open the dialer pre-filled (needs a tap to actually call).
  Future<bool> openDialer(String number) async =>
      launchUrl(Uri(scheme: 'tel', path: number));

  Future<void> dispose() => _disposePlayer();
}
