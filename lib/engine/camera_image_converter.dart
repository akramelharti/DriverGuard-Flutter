import 'dart:typed_data';
import 'dart:ui' show Size;

import 'package:camera/camera.dart';
import 'package:flutter/services.dart' show DeviceOrientation;
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../models/fatigue_metrics.dart';

// Helpers that bridge `package:camera` frames to Google ML Kit and ML Kit's
// output to the app's `FrameInput`. They replace the VisionCamera frame
// processor (`useFrameProcessor` + `detectFaces`) of the RN app.
//
// Everything image-related happens on the device; only the numbers derived from
// a frame (eye-open probabilities and head angles) ever leave this layer.

const Map<DeviceOrientation, int> _orientationDegrees = {
  DeviceOrientation.portraitUp: 0,
  DeviceOrientation.landscapeLeft: 90,
  DeviceOrientation.portraitDown: 180,
  DeviceOrientation.landscapeRight: 270,
};

/// Android `ImageFormat.NV21`.
const int _androidNv21 = 17;

/// How far an image must be rotated for ML Kit to see an upright face.
///
/// * iOS: the camera sensor orientation.
/// * Android: sensor orientation compensated by the current device orientation
///   (added for the front camera, subtracted for the back camera) — the recipe
///   from the `google_mlkit_commons` documentation.
InputImageRotation? computeImageRotation({
  required int sensorOrientation,
  required CameraLensDirection lensDirection,
  required DeviceOrientation deviceOrientation,
  required bool isAndroid,
}) {
  if (!isAndroid) {
    return InputImageRotationValue.fromRawValue(sensorOrientation);
  }
  final compensation = _orientationDegrees[deviceOrientation];
  if (compensation == null) {
    return null;
  }
  final degrees = lensDirection == CameraLensDirection.front
      ? (sensorOrientation + compensation) % 360
      : (sensorOrientation - compensation + 360) % 360;
  return InputImageRotationValue.fromRawValue(degrees);
}

/// Converts a 3-plane YUV_420_888 frame into a single NV21 buffer (the Y plane
/// followed by interleaved V/U samples), honouring row and pixel strides.
///
/// The CameraX backend already hands over NV21 when asked for it; this is the
/// safety net for devices / backends that still deliver separate planes.
Uint8List yuv420ToNv21({
  required int width,
  required int height,
  required Uint8List yBytes,
  required int yRowStride,
  required Uint8List uBytes,
  required Uint8List vBytes,
  required int uvRowStride,
  required int uvPixelStride,
}) {
  final chromaWidth = (width + 1) ~/ 2;
  final chromaHeight = (height + 1) ~/ 2;
  final out = Uint8List(width * height + 2 * chromaWidth * chromaHeight);

  // Luma: copy row by row, dropping any row padding.
  var o = 0;
  for (var row = 0; row < height; row++) {
    final start = row * yRowStride;
    out.setRange(o, o + width, yBytes, start);
    o += width;
  }

  // Chroma: NV21 is V then U for every 2x2 block. Some buffers end a byte
  // early on their last row, so fall back to neutral chroma (128) there.
  for (var row = 0; row < chromaHeight; row++) {
    final base = row * uvRowStride;
    for (var col = 0; col < chromaWidth; col++) {
      final index = base + col * uvPixelStride;
      out[o++] = index < vBytes.length ? vBytes[index] : 128;
      out[o++] = index < uBytes.length ? uBytes[index] : 128;
    }
  }
  return out;
}

/// Builds the ML Kit [InputImage] for a streamed camera frame, or null when the
/// frame can't be used (unknown rotation / unsupported pixel layout).
InputImage? inputImageFromCameraImage(
  CameraImage image, {
  required CameraDescription camera,
  required DeviceOrientation deviceOrientation,
  required bool isAndroid,
}) {
  final rotation = computeImageRotation(
    sensorOrientation: camera.sensorOrientation,
    lensDirection: camera.lensDirection,
    deviceOrientation: deviceOrientation,
    isAndroid: isAndroid,
  );
  if (rotation == null) {
    return null;
  }

  final size = Size(image.width.toDouble(), image.height.toDouble());

  if (isAndroid) {
    final Uint8List bytes;
    if (image.planes.length == 1 &&
        (image.format.group == ImageFormatGroup.nv21 ||
            image.format.raw == _androidNv21)) {
      // CameraX with ImageFormatGroup.nv21: one plane holding the NV21 buffer.
      bytes = image.planes.first.bytes;
    } else if (image.planes.length == 3) {
      final y = image.planes[0];
      final u = image.planes[1];
      final v = image.planes[2];
      bytes = yuv420ToNv21(
        width: image.width,
        height: image.height,
        yBytes: y.bytes,
        yRowStride: y.bytesPerRow,
        uBytes: u.bytes,
        vBytes: v.bytes,
        uvRowStride: u.bytesPerRow,
        uvPixelStride: u.bytesPerPixel ?? 1,
      );
    } else {
      return null;
    }
    return InputImage.fromBytes(
      bytes: bytes,
      metadata: InputImageMetadata(
        size: size,
        rotation: rotation,
        format: InputImageFormat.nv21,
        bytesPerRow: image.width,
      ),
    );
  }

  // iOS: a single BGRA8888 plane.
  final format = InputImageFormatValue.fromRawValue(image.format.raw as int);
  if (format != InputImageFormat.bgra8888 || image.planes.length != 1) {
    return null;
  }
  final plane = image.planes.first;
  return InputImage.fromBytes(
    bytes: plane.bytes,
    metadata: InputImageMetadata(
      size: size,
      rotation: rotation,
      format: format!,
      bytesPerRow: plane.bytesPerRow,
    ),
  );
}

/// ML Kit result -> the app's per-frame input.
///
/// The first face's average eye-openness is the EAR proxy (1 = wide open,
/// 0 = closed); a missing probability counts as "open". No faces -> a
/// "face lost" frame. Port of `handleFacesDetected` in `CameraView.tsx`.
FrameInput frameFromFaces(List<Face> faces) {
  if (faces.isEmpty) {
    return const FrameInput(faceDetected: false, ear: 0);
  }
  final face = faces.first;
  final left = face.leftEyeOpenProbability ?? 1;
  final right = face.rightEyeOpenProbability ?? 1;
  return FrameInput(
    faceDetected: true,
    ear: (left + right) / 2,
    pitch: face.headEulerAngleX,
    yaw: face.headEulerAngleY,
  );
}
