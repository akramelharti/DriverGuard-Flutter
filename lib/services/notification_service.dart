import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../i18n/i18n.dart';
import '../store/session_store.dart';

/// Port of `src/lib/notifications.ts` — the recurring "take a break" reminder.
class NotificationService {
  NotificationService({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const String channelId = 'reminders';
  static const int reminderId = 1001;

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) {
      return;
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_driverguard'),
        // Permission is requested lazily, only when a reminder is enabled.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    _initialized = true;
  }

  /// (Re)schedules the recurring reminder, cancelling any existing schedule
  /// first. `minutes <= 0` turns reminders off. Requests notification
  /// permission the first time it's enabled.
  Future<void> scheduleReminder({
    required int minutes,
    required String title,
    required String body,
  }) async {
    await init();
    await _plugin.cancelAll();
    if (minutes <= 0) {
      return;
    }

    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      await android.createNotificationChannel(
        const AndroidNotificationChannel(
          channelId,
          'Reminders',
          importance: Importance.defaultImportance,
        ),
      );
      var granted = await android.areNotificationsEnabled() ?? true;
      if (!granted) {
        granted = await android.requestNotificationsPermission() ?? false;
      }
      if (!granted) {
        return;
      }
    }
    final ios = _plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) {
      final granted =
          await ios.requestPermissions(alert: true, sound: true) ?? false;
      if (!granted) {
        return;
      }
    }

    await _plugin.periodicallyShowWithDuration(
      id: reminderId,
      repeatDurationInterval: Duration(minutes: minutes),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          'Reminders',
          importance: Importance.defaultImportance,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      title: title,
      body: body,
      // Inexact is plenty for a break reminder and avoids needing the
      // "exact alarms" permission on Android 12+.
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }
}

/// Port of `src/hooks/useReminders.ts`: keeps the scheduled reminder in sync
/// with the chosen interval (and re-texts it if the language changes).
class ReminderScheduler {
  ReminderScheduler({
    required this._store,
    required this._notifications,
  });

  final SessionStore _store;
  final NotificationService _notifications;

  int? _lastMinutes;
  Object? _lastLanguage;
  Future<void> _chain = Future<void>.value();

  void start() {
    _store.addListener(_onChanged);
    _onChanged();
  }

  void _onChanged() {
    if (!_store.hasHydrated) {
      return;
    }
    final minutes = _store.settings.reminderMinutes;
    final language = _store.settings.language;
    if (minutes == _lastMinutes && language == _lastLanguage) {
      return;
    }
    _lastMinutes = minutes;
    _lastLanguage = language;

    final title = translate(language, 'reminder.title');
    final body = translate(language, 'reminder.body');
    // Serialise so rapid changes can't interleave cancel/schedule calls.
    _chain = _chain
        .then(
          (_) => _notifications.scheduleReminder(
            minutes: minutes,
            title: title,
            body: body,
          ),
        )
        .catchError((Object e) {
      if (kDebugMode) {
        debugPrint('[DriverGuard] reminder scheduling failed: $e');
      }
    });
  }

  void dispose() => _store.removeListener(_onChanged);
}
