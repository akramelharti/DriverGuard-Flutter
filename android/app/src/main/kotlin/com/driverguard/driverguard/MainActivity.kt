package com.driverguard.driverguard

import android.content.Context
import android.content.Intent
import android.media.AudioManager
import android.net.Uri
import android.os.Build
import android.telephony.SmsManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlin.math.roundToInt

/**
 * Native bridge for the three Android-only features of the original React
 * Native app, which were separate Expo modules:
 *
 *  - modules/direct-sms    -> `sendDirectSms`   (SmsManager, no composer UI)
 *  - modules/phone-call    -> `callNumber`      (ACTION_CALL, no dialer UI)
 *  - modules/system-volume -> `getMediaVolume` / `setMediaVolume` (AudioManager)
 *
 * Dart side: `lib/services/native_bridge.dart`. The runtime permissions
 * (SEND_SMS, CALL_PHONE) are requested from Dart; without them the platform
 * throws a SecurityException, which is reported back as a PlatformException so
 * the caller can fall back to the system composer / dialer.
 */
class MainActivity : FlutterActivity() {

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result -> handle(call, result) }
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "sendDirectSms" -> {
                    val phone = call.argument<String>("phone")
                    val message = call.argument<String>("message")
                    if (phone == null || message == null) {
                        result.error("ARGUMENT", "phone and message are required", null)
                        return
                    }
                    sendDirectSms(phone, message)
                    result.success(true)
                }

                "callNumber" -> {
                    val phone = call.argument<String>("phone")
                    if (phone == null) {
                        result.error("ARGUMENT", "phone is required", null)
                        return
                    }
                    callNumber(phone)
                    result.success(true)
                }

                "getMediaVolume" -> result.success(getMediaVolume())

                "setMediaVolume" -> {
                    val fraction = call.argument<Double>("fraction")
                    if (fraction == null) {
                        result.error("ARGUMENT", "fraction is required", null)
                        return
                    }
                    setMediaVolume(fraction)
                    result.success(null)
                }

                else -> result.notImplemented()
            }
        } catch (e: SecurityException) {
            // Missing permission (or Do-Not-Disturb blocking a volume change).
            result.error("SECURITY", e.message, null)
        } catch (e: Exception) {
            result.error("NATIVE_ERROR", e.message, null)
        }
    }

    /**
     * Sends an SMS silently in the background via SmsManager. Requires the
     * SEND_SMS runtime permission.
     */
    private fun sendDirectSms(phone: String, message: String) {
        val smsManager: SmsManager? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            getSystemService(SmsManager::class.java)
        } else {
            @Suppress("DEPRECATION")
            SmsManager.getDefault()
        }
        checkNotNull(smsManager) { "SMS is not supported on this device" }

        val parts = smsManager.divideMessage(message)
        if (parts.size > 1) {
            smsManager.sendMultipartTextMessage(phone, null, parts, null, null)
        } else {
            smsManager.sendTextMessage(phone, null, message, null, null)
        }
    }

    /**
     * Places a call immediately via ACTION_CALL. Requires the CALL_PHONE
     * runtime permission.
     */
    private fun callNumber(phone: String) {
        val intent = Intent(Intent.ACTION_CALL, Uri.fromParts("tel", phone, null))
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        startActivity(intent)
    }

    private fun audioManager(): AudioManager =
        getSystemService(Context.AUDIO_SERVICE) as AudioManager

    /** Current media (STREAM_MUSIC) volume as a 0..1 fraction. */
    private fun getMediaVolume(): Double {
        val am = audioManager()
        val max = am.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
        val current = am.getStreamVolume(AudioManager.STREAM_MUSIC)
        return if (max <= 0) 0.0 else current.toDouble() / max.toDouble()
    }

    /**
     * Sets the media (STREAM_MUSIC) volume to a 0..1 fraction of the maximum.
     * May throw a SecurityException while "Do Not Disturb" is active.
     */
    private fun setMediaVolume(fraction: Double) {
        val am = audioManager()
        val max = am.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
        val index = (fraction.coerceIn(0.0, 1.0) * max).roundToInt()
        am.setStreamVolume(AudioManager.STREAM_MUSIC, index, 0)
    }

    companion object {
        /** Must match `AppConfig.nativeChannel` in Dart. */
        private const val CHANNEL = "com.driverguard.driverguard/native"
    }
}
