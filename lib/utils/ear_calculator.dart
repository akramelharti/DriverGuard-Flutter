import 'dart:math' as math;

import '../models/enums.dart';

/// Port of `src/utils/earCalculator.ts`.

class Point2D {
  const Point2D(this.x, this.y);
  final double x;
  final double y;
}

class FaceLandmarks {
  const FaceLandmarks({
    required this.leftEye,
    required this.rightEye,
    required this.noseTip,
    required this.chin,
    this.leftCheek,
    this.rightCheek,
  });

  final List<Point2D> leftEye;
  final List<Point2D> rightEye;
  final Point2D noseTip;
  final Point2D chin;
  final Point2D? leftCheek;
  final Point2D? rightCheek;
}

class SensitivityProfile {
  const SensitivityProfile({
    required this.earThreshold,
    required this.perclosThreshold,
    required this.drowsyFrameCount,
  });

  /// Eye openness below this counts as "closed".
  final double earThreshold;

  /// PERCLOS above this triggers DANGER.
  final double perclosThreshold;

  /// Consecutive closed-eye frames before WARNING.
  final int drowsyFrameCount;
}

/// Thresholds per sensitivity (Settings -> LOW / MEDIUM / HIGH).
const Map<Sensitivity, SensitivityProfile> kSensitivityProfiles = {
  Sensitivity.low: SensitivityProfile(
    earThreshold: 0.21,
    perclosThreshold: 0.2,
    drowsyFrameCount: 60,
  ),
  Sensitivity.medium: SensitivityProfile(
    earThreshold: 0.25,
    perclosThreshold: 0.15,
    drowsyFrameCount: 48,
  ),
  Sensitivity.high: SensitivityProfile(
    earThreshold: 0.28,
    perclosThreshold: 0.1,
    drowsyFrameCount: 36,
  ),
};

double _distance(Point2D a, Point2D b) {
  final dx = a.x - b.x;
  final dy = a.y - b.y;
  return math.sqrt(dx * dx + dy * dy);
}

/// EAR = (||p2-p6|| + ||p3-p5||) / (2 * ||p1-p4||)
/// Six points per eye, ordered from outer-corner clockwise.
/// Soukupová & Čech (2016).
double computeEyeAspectRatio(List<Point2D> eye) {
  if (eye.length < 6) {
    return 1;
  }
  final vertical1 = _distance(eye[1], eye[5]);
  final vertical2 = _distance(eye[2], eye[4]);
  final horizontal = _distance(eye[0], eye[3]);
  if (horizontal == 0) {
    return 1;
  }
  return (vertical1 + vertical2) / (2 * horizontal);
}

double computeAverageEar(FaceLandmarks landmarks) {
  final leftEar = computeEyeAspectRatio(landmarks.leftEye);
  final rightEar = computeEyeAspectRatio(landmarks.rightEye);
  return (leftEar + rightEar) / 2;
}

double _mean(List<Point2D> pts, double Function(Point2D) pick) {
  var sum = 0.0;
  for (final p in pts) {
    sum += pick(p);
  }
  return sum / pts.length;
}

/// Estimate head pose from nose tip + chin reference points.
/// Returns pitch (vertical tilt) and yaw (horizontal turn) in degrees,
/// approximated from 2D landmark offsets. Not metrically accurate but good
/// enough to flag head-drop or look-away events.
({double pitch, double yaw}) estimateHeadPose(
  FaceLandmarks landmarks,
  double frameWidth,
  double frameHeight,
) {
  final noseTip = landmarks.noseTip;
  final chin = landmarks.chin;

  final eyeMidY = (_mean(landmarks.leftEye, (p) => p.y) +
          _mean(landmarks.rightEye, (p) => p.y)) /
      2;
  final eyeMidX = (_mean(landmarks.leftEye, (p) => p.x) +
          _mean(landmarks.rightEye, (p) => p.x)) /
      2;

  final verticalSpan = chin.y - eyeMidY;
  final pitchRaw = (noseTip.y - eyeMidY) / math.max(verticalSpan, 1) - 0.5;
  final pitch = pitchRaw * 90;

  final faceWidth = math.max(frameWidth, 1);
  final yaw = ((noseTip.x - eyeMidX) / faceWidth) * 90;

  return (pitch: pitch, yaw: yaw);
}
