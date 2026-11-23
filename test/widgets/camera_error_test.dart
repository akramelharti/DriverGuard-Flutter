import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:driverguard/widgets/camera_view.dart';

void main() {
  group('describeCameraError (HUD error text)', () {
    test('a PlatformException keeps its code and ONLY the first line of the message', () {
      final error = PlatformException(
        code: 'InputImageConverterError',
        message: 'java.lang.NullPointerException: boom\n\tat a.b(C.java:1)\n\tat d.e(F.java:2)',
      );
      expect(
        describeCameraError(error),
        'InputImageConverterError: java.lang.NullPointerException: boom',
      );
    });

    test('a CameraException shows its code and description', () {
      expect(
        describeCameraError(CameraException('CameraAccessDenied', 'Permission denied')),
        'CameraAccessDenied: Permission denied',
      );
    });

    test('long messages are capped at 140 characters', () {
      final text = describeCameraError(Exception('x' * 400));
      expect(text.length, 140);
      expect(text, endsWith('...'));
    });

    test('plain errors fall back to toString', () {
      expect(describeCameraError(StateError('nope')), 'Bad state: nope');
    });
  });
}
