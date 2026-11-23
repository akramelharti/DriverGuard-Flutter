import 'package:flutter_test/flutter_test.dart';

import 'package:driverguard/models/enums.dart';
import 'package:driverguard/utils/ear_calculator.dart';

List<Point2D> _eye({required double halfOpening}) => [
      const Point2D(0, 0), // p1 outer corner
      Point2D(1, halfOpening), // p2
      Point2D(2, halfOpening), // p3
      const Point2D(3, 0), // p4 inner corner
      Point2D(2, -halfOpening), // p5
      Point2D(1, -halfOpening), // p6
    ];

void main() {
  group('computeEyeAspectRatio', () {
    test('open eye: (|p2-p6| + |p3-p5|) / (2 * |p1-p4|)', () {
      // vertical distances are 2 + 2, horizontal is 3 -> 4 / 6
      expect(computeEyeAspectRatio(_eye(halfOpening: 1)), closeTo(4 / 6, 1e-9));
    });

    test('closed eye is 0', () {
      expect(computeEyeAspectRatio(_eye(halfOpening: 0)), 0);
    });

    test('returns 1 (neutral) for malformed input', () {
      expect(computeEyeAspectRatio(const [Point2D(0, 0)]), 1);
      final degenerate = List.filled(6, const Point2D(5, 5)); // zero width
      expect(computeEyeAspectRatio(degenerate), 1);
    });

    test('computeAverageEar averages both eyes', () {
      final landmarks = FaceLandmarks(
        leftEye: _eye(halfOpening: 1), // 4/6
        rightEye: _eye(halfOpening: 0), // 0
        noseTip: const Point2D(0, 0),
        chin: const Point2D(0, 0),
      );
      expect(computeAverageEar(landmarks), closeTo(2 / 6, 1e-9));
    });
  });

  group('estimateHeadPose', () {
    FaceLandmarks face({required Point2D nose}) => FaceLandmarks(
          leftEye: List.filled(6, const Point2D(40, 50)),
          rightEye: List.filled(6, const Point2D(60, 50)),
          noseTip: nose,
          chin: const Point2D(50, 150),
        );

    test('centred nose -> zero pitch and yaw', () {
      final pose = estimateHeadPose(face(nose: const Point2D(50, 100)), 100, 200);
      expect(pose.pitch, closeTo(0, 1e-9));
      expect(pose.yaw, closeTo(0, 1e-9));
    });

    test('nose lower in the face -> positive pitch', () {
      // (110-50)/100 - 0.5 = 0.1 -> 9 degrees
      final pose = estimateHeadPose(face(nose: const Point2D(50, 110)), 100, 200);
      expect(pose.pitch, closeTo(9, 1e-9));
    });

    test('nose shifted right -> positive yaw scaled by frame width', () {
      // (60-50)/100 * 90 = 9 degrees
      final pose = estimateHeadPose(face(nose: const Point2D(60, 100)), 100, 200);
      expect(pose.yaw, closeTo(9, 1e-9));
    });
  });

  group('kSensitivityProfiles', () {
    test('match the documented thresholds', () {
      final low = kSensitivityProfiles[Sensitivity.low]!;
      final medium = kSensitivityProfiles[Sensitivity.medium]!;
      final high = kSensitivityProfiles[Sensitivity.high]!;

      expect((low.earThreshold, low.perclosThreshold, low.drowsyFrameCount),
          (0.21, 0.2, 60));
      expect(
          (medium.earThreshold, medium.perclosThreshold, medium.drowsyFrameCount),
          (0.25, 0.15, 48));
      expect((high.earThreshold, high.perclosThreshold, high.drowsyFrameCount),
          (0.28, 0.1, 36));
    });

    test('higher sensitivity triggers earlier', () {
      final low = kSensitivityProfiles[Sensitivity.low]!;
      final high = kSensitivityProfiles[Sensitivity.high]!;
      expect(high.earThreshold, greaterThan(low.earThreshold));
      expect(high.perclosThreshold, lessThan(low.perclosThreshold));
      expect(high.drowsyFrameCount, lessThan(low.drowsyFrameCount));
    });
  });
}
