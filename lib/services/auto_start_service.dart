import 'dart:async';

import 'package:battery_plus/battery_plus.dart';
import 'package:flutter/widgets.dart';

import '../navigation/app_navigator.dart';
import '../store/auth_store.dart';
import '../store/session_store.dart';

/// Port of `src/hooks/useAutoStartOnCharging.ts`.
///
/// When "Auto-start when charging" is enabled, begins a monitoring session the
/// moment the phone is plugged in — the typical "I just started driving"
/// signal for a dash-mounted phone. It fires only on the unplugged -> charging
/// transition, and never while a session is already running or the Monitor
/// screen is open, so it won't hijack the app or loop after a session ends
/// while the phone is still plugged in.
class AutoStartService {
  AutoStartService({
    required this._store,
    required this._auth,
    required this._navigatorKey,
    required this._routes,
    Battery? battery,
  }) : _battery = battery ?? Battery();

  final SessionStore _store;
  final AuthStore _auth;
  final GlobalKey<NavigatorState> _navigatorKey;
  final RouteTracker _routes;
  final Battery _battery;

  StreamSubscription<BatteryState>? _subscription;
  BatteryState? _lastState;
  bool _enabled = false;

  void start() {
    _store.addListener(_syncSubscription);
    _syncSubscription();
  }

  void _syncSubscription() {
    final enabled = _store.settings.autoStartOnCharging;
    if (enabled == _enabled) {
      return;
    }
    _enabled = enabled;
    if (enabled) {
      unawaited(_subscribe());
    } else {
      unawaited(_subscription?.cancel());
      _subscription = null;
    }
  }

  Future<void> _subscribe() async {
    try {
      _lastState = await _battery.batteryState;
    } catch (_) {
      _lastState = null;
    }
    if (!_enabled) {
      return; // switched off while we were reading the state
    }
    await _subscription?.cancel();
    _subscription = _battery.onBatteryStateChanged.listen(
      _onBatteryState,
      onError: (Object _) {},
    );
  }

  static bool _pluggedIn(BatteryState? s) =>
      s == BatteryState.charging || s == BatteryState.full;

  void _onBatteryState(BatteryState state) {
    final wasPluggedIn = _pluggedIn(_lastState);
    _lastState = state;
    if (!_pluggedIn(state) || wasPluggedIn) {
      return; // only the unplugged -> plugged transition counts
    }
    if (_store.isMonitoring) {
      return;
    }
    // Only valid once signed in (the Monitor screen is behind the auth gate).
    if (!_auth.isSignedIn) {
      return;
    }
    final navigator = _navigatorKey.currentState;
    if (navigator == null || _routes.isMonitorOpen) {
      return;
    }
    unawaited(navigator.pushNamed(AppRoutes.monitor));
  }

  void dispose() {
    _store.removeListener(_syncSubscription);
    unawaited(_subscription?.cancel());
    _subscription = null;
  }
}
