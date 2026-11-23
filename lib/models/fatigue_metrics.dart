import 'enums.dart';

/// Live fatigue metrics for the HUD (port of `FatigueMetrics`).
class FatigueMetrics {
  const FatigueMetrics({
    required this.ear,
    required this.perclos,
    required this.blinkRate,
    required this.headPitch,
    required this.headYaw,
    required this.alertLevel,
  });

  /// Eye openness proxy: 1 = wide open, 0 = closed.
  final double ear;

  /// Share of samples with eyes closed over the last 30 s (0..1).
  final double perclos;

  /// Blinks counted over the last 60 s.
  final int blinkRate;

  /// Head pitch / yaw in degrees.
  final double headPitch;
  final double headYaw;
  final AlertLevel alertLevel;

  /// State before the first frame arrives.
  static const FatigueMetrics initial = FatigueMetrics(
    ear: 1,
    perclos: 0,
    blinkRate: 0,
    headPitch: 0,
    headYaw: 0,
    alertLevel: AlertLevel.safe,
  );
}

/// One analysed camera frame handed to the fatigue engine
/// (port of `FrameInput` in `useFaceDetection.ts`).
class FrameInput {
  const FrameInput({
    this.ear,
    this.pitch,
    this.yaw,
    this.faceDetected = false,
  });

  /// Average of ML Kit's left/right eye-open probabilities (EAR proxy).
  final double? ear;
  final double? pitch;
  final double? yaw;
  final bool faceDetected;
}
