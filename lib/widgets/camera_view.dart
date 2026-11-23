import 'dart:async';
import 'dart:io' show Platform;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:ionicons/ionicons.dart';
import 'package:permission_handler/permission_handler.dart';

import '../engine/camera_image_converter.dart';
import '../i18n/i18n.dart';
import '../models/fatigue_metrics.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'app_dialogs.dart';

enum _CameraStatus { starting, ready, permissionDenied, noFrontCamera, failed }

/// Short, human-readable text for a camera / ML Kit failure: just the first line
/// of the message (a [PlatformException] carries a whole Java stack trace), capped
/// in length so the HUD card stays small.
String describeCameraError(Object error) {
  final String raw;
  if (error is PlatformException) {
    raw = '${error.code}: ${error.message ?? ''}';
  } else if (error is CameraException) {
    raw = '${error.code}: ${error.description ?? ''}';
  } else {
    raw = error.toString();
  }
  final firstLine = raw.split('\n').first.trim();
  return firstLine.length <= 140
      ? firstLine
      : '${firstLine.substring(0, 137)}...';
}

/// Live front-camera preview that feeds on-device face analysis.
///
/// Port of `CameraView.tsx`. VisionCamera's frame processor + ML Kit
/// `detectFaces` become `package:camera`'s image stream + `google_mlkit_face_detection`:
/// every analysed frame yields a [FrameInput] (average eye-openness = EAR proxy,
/// plus head pitch / yaw). Fully offline — no image is ever stored or uploaded.
class CameraView extends StatefulWidget {
  const CameraView({
    super.key,
    required this.onFrame,
    this.active = true,
    this.onError,
    this.minFrameIntervalMs = 90,
  });

  /// Receives one [FrameInput] per analysed frame (~10 per second).
  final void Function(FrameInput frame) onFrame;

  /// While false the stream is paused.
  final bool active;

  /// Reports a camera / detector failure (null clears it).
  final void Function(String? message)? onError;

  /// Minimum gap between analysed frames. 90 ms yields ~10 fps from a 30 fps
  /// camera (every third frame) — the rate the sensitivity thresholds assume.
  final int minFrameIntervalMs;

  @override
  State<CameraView> createState() => _CameraViewState();
}

class _CameraViewState extends State<CameraView> with WidgetsBindingObserver {
  _CameraStatus _status = _CameraStatus.starting;
  String? _errorText;

  CameraController? _controller;
  CameraDescription? _camera;
  late final FaceDetector _detector;

  bool _busy = false;
  bool _starting = false;
  bool _disposed = false;
  bool _askedPermission = false;
  int _generation = 0;
  final Stopwatch _clock = Stopwatch()..start();
  int _lastFrameMs = -1000000;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _detector = FaceDetector(
      options: FaceDetectorOptions(
        enableClassification: true, // eye-open probabilities
        enableLandmarks: false,
        enableContours: false,
        enableTracking: false,
        performanceMode: FaceDetectorMode.fast,
      ),
    );
    unawaited(_start());
  }

  @override
  void didUpdateWidget(CameraView old) {
    super.didUpdateWidget(old);
    final controller = _controller;
    if (controller == null || old.active == widget.active) {
      return;
    }
    if (widget.active) {
      unawaited(_startStream(controller));
    } else {
      unawaited(_stopStream(controller));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        // Release the camera while the app is in the background.
        unawaited(_stopCamera());
      case AppLifecycleState.resumed:
        // Also picks up a permission the user just granted in system settings.
        if (_controller == null && !_starting) {
          unawaited(_start());
        }
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        break;
    }
  }

  // ---- Start / stop -------------------------------------------------------------

  Future<void> _start() async {
    if (_starting || _disposed) {
      return;
    }
    _starting = true;
    final generation = ++_generation;
    try {
      // 1. Camera permission.
      var status = await Permission.camera.status;
      if (!status.isGranted) {
        status = await Permission.camera.request();
      }
      if (_stale(generation)) {
        return;
      }
      if (!status.isGranted) {
        _setStatus(_CameraStatus.permissionDenied);
        if (!_askedPermission) {
          _askedPermission = true;
          unawaited(_showPermissionDialog());
        }
        return;
      }

      // 2. Front camera.
      final cameras = await availableCameras();
      if (_stale(generation)) {
        return;
      }
      final front = cameras
          .where((c) => c.lensDirection == CameraLensDirection.front)
          .toList();
      if (front.isEmpty) {
        _setStatus(_CameraStatus.noFrontCamera);
        return;
      }
      _camera = front.first;

      // 3. Controller (NV21 on Android / BGRA on iOS is what ML Kit consumes).
      final controller = CameraController(
        _camera!,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: Platform.isAndroid
            ? ImageFormatGroup.nv21
            : ImageFormatGroup.bgra8888,
      );
      await controller.initialize();
      if (_stale(generation)) {
        await controller.dispose();
        return;
      }
      _controller = controller;
      if (widget.active) {
        await _startStream(controller);
      }
      if (_stale(generation)) {
        return;
      }
      widget.onError?.call(null);
      _setStatus(_CameraStatus.ready);
    } on CameraException catch (e) {
      if (_stale(generation)) {
        return;
      }
      if (e.code.toLowerCase().contains('accessdenied')) {
        _setStatus(_CameraStatus.permissionDenied);
      } else {
        _fail(describeCameraError(e));
      }
    } catch (e) {
      if (!_stale(generation)) {
        _fail(describeCameraError(e));
      }
    } finally {
      _starting = false;
    }
  }

  bool _stale(int generation) =>
      _disposed || !mounted || generation != _generation;

  Future<void> _startStream(CameraController controller) async {
    if (controller.value.isStreamingImages) {
      return;
    }
    await controller.startImageStream(_onImage);
  }

  Future<void> _stopStream(CameraController controller) async {
    try {
      if (controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
    } catch (_) {
      // already stopped
    }
  }

  Future<void> _stopCamera() async {
    _generation++; // invalidates any start() in flight
    final controller = _controller;
    _controller = null;
    if (controller != null) {
      await _stopStream(controller);
      try {
        await controller.dispose();
      } catch (_) {
        // already disposed
      }
    }
    if (mounted && !_disposed) {
      setState(() => _status = _CameraStatus.starting);
    }
  }

  void _setStatus(_CameraStatus status) {
    if (mounted && !_disposed) {
      setState(() => _status = status);
    }
  }

  void _fail(String message) {
    _errorText = message;
    widget.onError?.call(message);
    _setStatus(_CameraStatus.failed);
  }

  Future<void> _showPermissionDialog() async {
    if (!mounted) {
      return;
    }
    final openSettings = await showConfirmDialog(
      context,
      title: context.tr('camera.needed'),
      message: context.tr('camera.alertBody'),
      confirmLabel: context.tr('common.openSettings'),
      cancelLabel: context.tr('common.cancel'),
    );
    if (openSettings) {
      await openAppSettings();
    }
  }

  // ---- Frame analysis --------------------------------------------------------------

  void _onImage(CameraImage image) {
    if (!widget.active || _busy) {
      return;
    }
    final now = _clock.elapsedMilliseconds;
    if (now - _lastFrameMs < widget.minFrameIntervalMs) {
      return; // drop: keeps analysis at ~10 fps and saves battery
    }
    _lastFrameMs = now;
    _busy = true;
    unawaited(_analyse(image));
  }

  Future<void> _analyse(CameraImage image) async {
    try {
      final controller = _controller;
      final camera = _camera;
      if (controller == null || camera == null) {
        return;
      }
      final input = inputImageFromCameraImage(
        image,
        camera: camera,
        deviceOrientation: controller.value.deviceOrientation,
        isAndroid: Platform.isAndroid,
      );
      if (input == null) {
        return;
      }
      final faces = await _detector.processImage(input);
      if (_disposed || !mounted) {
        return;
      }
      widget.onFrame(frameFromFaces(faces));
    } catch (e) {
      if (!_disposed && mounted) {
        widget.onError?.call(describeCameraError(e));
      }
    } finally {
      _busy = false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_stopCamera());
    unawaited(_detector.close());
    super.dispose();
  }

  // ---- UI ----------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    switch (_status) {
      case _CameraStatus.starting:
        return ColoredBox(
          color: c.background,
          child: const Center(child: CircularProgressIndicator()),
        );
      case _CameraStatus.permissionDenied:
        return _Placeholder(
          icon: Ionicons.cameraOutline,
          title: context.t('camera.needed'),
          hint: context.t('camera.neededHint'),
        );
      case _CameraStatus.noFrontCamera:
        return _Placeholder(
          icon: Ionicons.cameraReverseOutline,
          title: context.t('camera.noFront'),
          hint: context.t('camera.noFrontHint'),
        );
      case _CameraStatus.failed:
        return _Placeholder(
          icon: Ionicons.alertCircle,
          title: context.t('hud.detectError'),
          hint: _errorText ?? '',
        );
      case _CameraStatus.ready:
        final controller = _controller;
        final previewSize = controller?.value.previewSize;
        if (controller == null ||
            !controller.value.isInitialized ||
            previewSize == null) {
          return ColoredBox(color: c.background);
        }
        // Cover the whole screen, cropping instead of letterboxing. On Android
        // the reported preview size is landscape, so swap width / height.
        return ClipRect(
          child: SizedBox.expand(
            child: FittedBox(
              fit: BoxFit.cover,
              child: SizedBox(
                width: previewSize.height,
                height: previewSize.width,
                child: CameraPreview(controller),
              ),
            ),
          ),
        );
    }
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({
    required this.icon,
    required this.title,
    required this.hint,
  });

  final IconData icon;
  final String title;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      color: c.background,
      padding: const EdgeInsets.all(Spacing.xl),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 40, color: c.textSecondary),
          const SizedBox(height: Spacing.md),
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppText.h3.copyWith(color: c.textPrimary),
          ),
          const SizedBox(height: Spacing.sm),
          Text(
            hint,
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(color: c.textSecondary, height: 1.4),
          ),
        ],
      ),
    );
  }
}
