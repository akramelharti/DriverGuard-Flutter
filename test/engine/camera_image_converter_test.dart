import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:camera/camera.dart';
import 'package:flutter/services.dart' show DeviceOrientation;
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import 'package:driverguard/engine/camera_image_converter.dart';

Face _face({double? left, double? right, double? pitch, double? yaw}) => Face(
      boundingBox: const Rect.fromLTWH(0, 0, 10, 10),
      landmarks: const {},
      contours: const {},
      headEulerAngleX: pitch,
      headEulerAngleY: yaw,
      leftEyeOpenProbability: left,
      rightEyeOpenProbability: right,
    );

void main() {
  group('computeImageRotation', () {
    test('Android front camera, portrait: rotation equals the sensor orientation', () {
      expect(
        computeImageRotation(
          sensorOrientation: 270,
          lensDirection: CameraLensDirection.front,
          deviceOrientation: DeviceOrientation.portraitUp,
          isAndroid: true,
        ),
        InputImageRotation.rotation270deg,
      );
    });

    test('Android front camera adds the device rotation', () {
      expect(
        computeImageRotation(
          sensorOrientation: 90,
          lensDirection: CameraLensDirection.front,
          deviceOrientation: DeviceOrientation.landscapeLeft, // 90
          isAndroid: true,
        ),
        InputImageRotation.rotation180deg,
      );
    });

    test('Android back camera subtracts the device rotation', () {
      expect(
        computeImageRotation(
          sensorOrientation: 90,
          lensDirection: CameraLensDirection.back,
          deviceOrientation: DeviceOrientation.portraitUp,
          isAndroid: true,
        ),
        InputImageRotation.rotation90deg,
      );
      expect(
        computeImageRotation(
          sensorOrientation: 90,
          lensDirection: CameraLensDirection.back,
          deviceOrientation: DeviceOrientation.landscapeLeft, // 90
          isAndroid: true,
        ),
        InputImageRotation.rotation0deg,
      );
    });

    test('iOS uses the raw sensor orientation', () {
      expect(
        computeImageRotation(
          sensorOrientation: 90,
          lensDirection: CameraLensDirection.front,
          deviceOrientation: DeviceOrientation.portraitUp,
          isAndroid: false,
        ),
        InputImageRotation.rotation90deg,
      );
    });

    test('unsupported angles give null', () {
      expect(
        computeImageRotation(
          sensorOrientation: 45,
          lensDirection: CameraLensDirection.front,
          deviceOrientation: DeviceOrientation.portraitUp,
          isAndroid: true,
        ),
        isNull,
      );
    });
  });

  group('yuv420ToNv21', () {
    test('drops luma row padding and interleaves V before U', () {
      // 4x2 image. Y rows are padded to a stride of 6.
      final y = Uint8List.fromList([1, 2, 3, 4, 0, 0, 5, 6, 7, 8, 0, 0]);
      // One chroma row of 2 samples, tightly packed (pixel stride 1).
      final u = Uint8List.fromList([10, 11]);
      final v = Uint8List.fromList([20, 21]);

      final out = yuv420ToNv21(
        width: 4,
        height: 2,
        yBytes: y,
        yRowStride: 6,
        uBytes: u,
        vBytes: v,
        uvRowStride: 2,
        uvPixelStride: 1,
      );
      expect(out, [1, 2, 3, 4, 5, 6, 7, 8, 20, 10, 21, 11]);
    });

    test('handles semi-planar chroma (pixel stride 2)', () {
      final y = Uint8List.fromList(List.generate(8, (i) => i + 1));
      // U and V samples interleaved in memory: U0 V0 U1 V1 -> stride 2 views.
      final u = Uint8List.fromList([10, 20, 11, 21]);
      final v = Uint8List.fromList([20, 11, 21, 0]);
      final out = yuv420ToNv21(
        width: 4,
        height: 2,
        yBytes: y,
        yRowStride: 4,
        uBytes: u,
        vBytes: v,
        uvRowStride: 4,
        uvPixelStride: 2,
      );
      // chroma sample i is read at index i * 2 from each plane
      expect(out.sublist(8), [20, 10, 21, 11]);
    });

    test('pads missing trailing chroma bytes with neutral 128', () {
      final y = Uint8List(8);
      final u = Uint8List.fromList([10]); // second sample missing
      final v = Uint8List.fromList([20]);
      final out = yuv420ToNv21(
        width: 4,
        height: 2,
        yBytes: y,
        yRowStride: 4,
        uBytes: u,
        vBytes: v,
        uvRowStride: 2,
        uvPixelStride: 1,
      );
      expect(out.sublist(8), [20, 10, 128, 128]);
    });

    test('output size is w*h*3/2 for even sizes and rounds chroma up for odd', () {
      final even = yuv420ToNv21(
        width: 4,
        height: 4,
        yBytes: Uint8List(16),
        yRowStride: 4,
        uBytes: Uint8List(4),
        vBytes: Uint8List(4),
        uvRowStride: 2,
        uvPixelStride: 1,
      );
      expect(even.length, 24);

      final odd = yuv420ToNv21(
        width: 3,
        height: 3,
        yBytes: Uint8List(9),
        yRowStride: 3,
        uBytes: Uint8List(4),
        vBytes: Uint8List(4),
        uvRowStride: 2,
        uvPixelStride: 1,
      );
      expect(odd.length, 9 + 2 * 2 * 2);
    });
  });

  group('frameFromFaces', () {
    test('no face -> a "face lost" frame', () {
      final f = frameFromFaces(const []);
      expect(f.faceDetected, isFalse);
      expect(f.ear, 0);
    });

    test('EAR is the mean of both eye-open probabilities', () {
      final f = frameFromFaces([_face(left: 0.2, right: 0.4, pitch: 5, yaw: -7)]);
      expect(f.faceDetected, isTrue);
      expect(f.ear, closeTo(0.3, 1e-9));
      expect(f.pitch, 5);
      expect(f.yaw, -7);
    });

    test('a missing probability counts as an open eye', () {
      expect(frameFromFaces([_face(left: 0.2)]).ear, closeTo(0.6, 1e-9));
      expect(frameFromFaces([_face()]).ear, 1);
    });

    test('only the first face is used', () {
      final f = frameFromFaces([_face(left: 0, right: 0), _face(left: 1, right: 1)]);
      expect(f.ear, 0);
    });
  });
}
