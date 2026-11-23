import 'package:flutter/foundation.dart';

import '../models/enums.dart';
import '../models/fatigue_metrics.dart';
import '../store/session_store.dart';
import '../utils/ear_calculator.dart';
import '../utils/perclos_tracker.dart';

/// Port of `src/hooks/useFaceDetection.ts`.
///
/// Turns per-frame eye-openness (EAR proxy) + head angles into PERCLOS,
/// blink rate, a drowsy-frame streak and an [AlertLevel]. All maths run off the
/// numbers the on-device ML Kit detector produces — no image data ever reaches
/// this class.
///
/// **Frame-rate contract:** the thresholds in [kSensitivityProfiles]
/// (`drowsyFrameCount`: 36 / 48 / 60) are expressed in frames at ~10 fps, so the
/// caller must feed at most ~10 frames per second. `CameraView` enforces that
/// by dropping frames *before* running ML Kit (cheaper than the RN version,
/// which analysed every frame and throttled afterwards).
class FatigueEngine extends ChangeNotifier {
  FatigueEngine({required this._store, int Function()? clock})
      : _now = clock ?? _systemNow;

  /// Target analysis rate the thresholds were calibrated for.
  static const int targetFps = 10;

  /// Minimum gap between two FATIGUE events while DANGER persists.
  static const int fatigueLogIntervalMs = 5000;

  static int _systemNow() => DateTime.now().millisecondsSinceEpoch;

  final SessionStore _store;
  final int Function() _now;

  final PerclosTracker _perclos = PerclosTracker(windowMs: 30000);
  final BlinkRateCounter _blinks = BlinkRateCounter(windowMs: 60000);
  int _drowsyFrames = 0;
  double _earSum = 0;
  int _earSampleCount = 0;
  int? _drowsyStartedAt;
  int _fatigueLoggedAt = 0;

  /// Latest metrics (unchanged while no face is visible).
  FatigueMetrics metrics = FatigueMetrics.initial;

  /// How long the eyes have currently been below the EAR threshold.
  int drowsyStreakMs = 0;

  /// True when the last analysed frame had no face.
  bool faceLost = false;

  /// Surfaced in the HUD when the camera / detector fails. (Always null in the
  /// RN app; here `CameraView` reports camera or ML Kit failures through it.)
  String? detectError;

  /// Called once per analysed frame that contained a face — the Flutter
  /// equivalent of the RN `useEffect(..., [metrics])` in `MonitorScreen`.
  void Function(FatigueMetrics metrics)? onMetrics;

  /// Mean EAR over the whole session so far.
  double get averageEar => _earSampleCount > 0 ? _earSum / _earSampleCount : 0;

  void reset() {
    _perclos.reset();
    _blinks.reset();
    _drowsyFrames = 0;
    _earSum = 0;
    _earSampleCount = 0;
    _drowsyStartedAt = null;
    _fatigueLoggedAt = 0;
    metrics = FatigueMetrics.initial;
    drowsyStreakMs = 0;
    faceLost = false;
    detectError = null;
    notifyListeners();
  }

  /// Sets / clears the HUD error banner.
  void reportError(String? message) {
    if (detectError == message) {
      return;
    }
    detectError = message;
    notifyListeners();
  }

  /// Feeds one analysed frame.
  void consume(FrameInput frame) {
    final now = _now();

    final ear = frame.ear;
    if (ear == null || !frame.faceDetected) {
      if (!faceLost) {
        faceLost = true;
        notifyListeners();
      }
      return;
    }
    faceLost = false;
    detectError = null;

    final profile = kSensitivityProfiles[_store.settings.sensitivity]!;
    final pitch = frame.pitch ?? 0;
    final yaw = frame.yaw ?? 0;

    _perclos.addSample(now, ear, profile.earThreshold);
    _blinks.update(now, ear, profile.earThreshold);
    _earSum += ear;
    _earSampleCount += 1;

    final perclos = _perclos.getScore();
    final blinkRate = _blinks.getBlinksPerMinute();

    if (ear < profile.earThreshold) {
      _drowsyFrames += 1;
      _drowsyStartedAt ??= now;
    } else {
      _drowsyStartedAt = null;
      _drowsyFrames = 0;
    }

    final startedAt = _drowsyStartedAt;
    final drowsyMs = startedAt != null ? now - startedAt : 0;

    var alertLevel = AlertLevel.safe;

    if (perclos > profile.perclosThreshold) {
      alertLevel = AlertLevel.danger;
      if (now - _fatigueLoggedAt > fatigueLogIntervalMs) {
        _fatigueLoggedAt = now;
        _store.logEvent(
          timestamp: now,
          type: EventType.fatigue,
          earValue: ear,
          perclosValue: perclos,
          durationMs: 0,
        );
      }
    } else if (_drowsyFrames >= profile.drowsyFrameCount) {
      alertLevel = AlertLevel.warning;
      // Log the DROWSY event once, when the streak first reaches the limit.
      if (_drowsyFrames == profile.drowsyFrameCount) {
        _store.logEvent(
          timestamp: now,
          type: EventType.drowsy,
          earValue: ear,
          perclosValue: perclos,
          durationMs: drowsyMs,
        );
      }
    }

    drowsyStreakMs = drowsyMs;
    metrics = FatigueMetrics(
      ear: ear,
      perclos: perclos,
      blinkRate: blinkRate,
      headPitch: pitch,
      headYaw: yaw,
      alertLevel: alertLevel,
    );
    notifyListeners();
    onMetrics?.call(metrics);
  }
}
