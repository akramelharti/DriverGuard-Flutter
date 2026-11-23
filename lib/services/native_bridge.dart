import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../config/app_config.dart';

/// Dart side of the three small Android-only native modules the RN app had
/// (`modules/direct-sms`, `modules/phone-call`, `modules/system-volume`).
/// They are implemented in `android/app/src/main/kotlin/.../MainActivity.kt`
/// behind one [MethodChannel].
///
/// Everything here is a no-op / `false` / `null` off Android (iOS forbids
/// silent SMS, silent calls and programmatic volume changes), so callers fall
/// back to the system composer / dialer exactly like the RN code did.
class NativeBridge {
  NativeBridge({MethodChannel? channel, bool? isAndroid})
      : _channel = channel ?? const MethodChannel(AppConfig.nativeChannel),
        _isAndroid = isAndroid ?? (!kIsWeb && Platform.isAndroid);

  final MethodChannel _channel;
  final bool _isAndroid;

  /// True only on Android, where the native handlers exist.
  bool get isAvailable => _isAndroid;

  /// Sends an SMS silently (no composer UI) via `SmsManager`. Requires the
  /// `SEND_SMS` runtime permission; otherwise the native call throws a
  /// [PlatformException] so the caller can fall back to the composer.
  Future<bool> sendDirectSms(String phone, String message) async {
    if (!isAvailable) {
      return false;
    }
    final ok = await _channel.invokeMethod<bool>('sendDirectSms', {
      'phone': phone,
      'message': message,
    });
    return ok ?? false;
  }

  /// Dials immediately via `ACTION_CALL`. Requires `CALL_PHONE`; otherwise
  /// throws so the caller can fall back to opening the dialer.
  Future<bool> callNumber(String phone) async {
    if (!isAvailable) {
      return false;
    }
    final ok = await _channel.invokeMethod<bool>('callNumber', {
      'phone': phone,
    });
    return ok ?? false;
  }

  /// Current media (STREAM_MUSIC) volume as a 0..1 fraction, or null when
  /// unavailable.
  Future<double?> getMediaVolume() async {
    if (!isAvailable) {
      return null;
    }
    return _channel.invokeMethod<double>('getMediaVolume');
  }

  /// Sets the media volume to a 0..1 fraction of the maximum. May throw while
  /// "Do Not Disturb" blocks volume changes — callers ignore that.
  Future<void> setMediaVolume(double fraction) async {
    if (!isAvailable) {
      return;
    }
    await _channel.invokeMethod<void>('setMediaVolume', {
      'fraction': fraction,
    });
  }
}
