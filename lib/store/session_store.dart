import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';
import '../models/app_settings.dart';
import '../models/drive_session.dart';
import '../models/drowsiness_event.dart';
import '../models/enums.dart';

/// Port of `src/store/sessionStore.ts` (zustand + `persist`).
///
/// Holds the current session, the session history, user settings and a few
/// runtime flags. `history`, `settings` and `onboardingComplete` are persisted
/// (same `partialize` as the RN store); everything else is in-memory only.
///
/// State objects are immutable and replaced on change, so listeners can use
/// `identical(old, new)` to detect what changed (see `SyncService`).
class SessionStore extends ChangeNotifier {
  SessionStore({
    this._prefs,
    int Function()? clock,
    Random? random,
  })  : _now = clock ?? _systemNow,
        _random = random ?? Random();

  /// Most recent sessions kept (`slice(0, 50)` in the RN store).
  static const int maxHistory = 50;

  static int _systemNow() => DateTime.now().millisecondsSinceEpoch;

  final SharedPreferences? _prefs;
  final int Function() _now;
  final Random _random;

  // ---- State ----------------------------------------------------------------

  DriveSession? currentSession;
  List<DriveSession> history = const [];
  AppSettings settings = const AppSettings();
  bool isMonitoring = false;

  /// Runtime mute flag (Monitor screen button). Initialised from
  /// `settings.mute` and kept in sync when that setting changes.
  bool isMuted = false;
  int? snoozedUntil;
  bool onboardingComplete = false;
  bool hasHydrated = false;

  // ---- Selectors ------------------------------------------------------------

  /// `selectLastSession`.
  DriveSession? get lastSession => history.isEmpty ? null : history.first;

  /// `selectIsSnoozed` — evaluated against the clock at call time.
  bool get isSnoozed => snoozedUntil != null && snoozedUntil! > _now();

  // ---- Persistence ----------------------------------------------------------

  /// Loads the persisted state (if any) and marks the store as hydrated.
  /// Never throws: corrupt data simply results in a fresh state.
  void hydrate() {
    final raw = _prefs?.getString(AppConfig.storageKey);
    if (raw != null) {
      try {
        final decoded = jsonDecode(raw);
        final state = decoded is Map ? decoded['state'] : null;
        if (state is Map) {
          final rawHistory = state['history'];
          history = [
            if (rawHistory is List)
              for (final h in rawHistory)
                if (h is Map) DriveSession.fromJson(Map<String, dynamic>.from(h)),
          ].take(maxHistory).toList(growable: false);
          final rawSettings = state['settings'];
          settings = AppSettings.fromJson(
            rawSettings is Map ? Map<String, dynamic>.from(rawSettings) : null,
          );
          onboardingComplete = state['onboardingComplete'] == true;
        }
      } catch (_) {
        // Corrupt payload -> start fresh.
      }
    }
    isMuted = settings.mute;
    hasHydrated = true;
    notifyListeners();
  }

  void _persist() {
    final prefs = _prefs;
    if (prefs == null) {
      return;
    }
    final payload = jsonEncode({
      'state': {
        'history': history.map((s) => s.toJson()).toList(),
        'settings': settings.toJson(),
        'onboardingComplete': onboardingComplete,
      },
      'version': AppConfig.storageVersion,
    });
    unawaited(prefs.setString(AppConfig.storageKey, payload));
  }

  // ---- Helpers --------------------------------------------------------------

  /// `${Date.now().toString(36)}-${random base36}` like the RN `newId()`.
  String newId() {
    final rand = _random.nextInt(2176782336).toRadixString(36).padLeft(6, '0');
    return '${_now().toRadixString(36)}-$rand';
  }

  // ---- Session lifecycle ----------------------------------------------------

  void startSession() {
    currentSession = DriveSession(
      id: newId(),
      startedAt: _now(),
      endedAt: null,
      durationMs: 0,
      events: const [],
      averageBlinkRate: 0,
      averageEar: 0,
      maxPerclos: 0,
      riskScore: 0,
    );
    isMonitoring = true;
    snoozedUntil = null;
    notifyListeners();
  }

  void endSession({
    required double averageBlinkRate,
    required double averageEar,
    required double maxPerclos,
    required int riskScore,
  }) {
    final current = currentSession;
    if (current == null) {
      isMonitoring = false;
      notifyListeners();
      return;
    }
    final endedAt = _now();
    final completed = current.copyWith(
      endedAt: endedAt,
      durationMs: endedAt - current.startedAt,
      averageBlinkRate: averageBlinkRate,
      averageEar: averageEar,
      maxPerclos: maxPerclos,
      riskScore: riskScore,
    );
    currentSession = null;
    isMonitoring = false;
    history = [completed, ...history].take(maxHistory).toList(growable: false);
    _persist();
    notifyListeners();
  }

  void logEvent({
    required int timestamp,
    required EventType type,
    required double earValue,
    required double perclosValue,
    required int durationMs,
  }) {
    final current = currentSession;
    if (current == null) {
      return;
    }
    currentSession = current.copyWith(
      events: [
        ...current.events,
        DrowsinessEvent(
          id: newId(),
          timestamp: timestamp,
          type: type,
          earValue: earValue,
          perclosValue: perclosValue,
          durationMs: durationMs,
        ),
      ],
    );
    notifyListeners();
  }

  // ---- Runtime flags --------------------------------------------------------

  void setMonitoring(bool v) {
    isMonitoring = v;
    notifyListeners();
  }

  void setMuted(bool v) {
    isMuted = v;
    notifyListeners();
  }

  void snoozeFor(Duration duration) {
    snoozedUntil = _now() + duration.inMilliseconds;
    notifyListeners();
  }

  void clearSnooze() {
    snoozedUntil = null;
    notifyListeners();
  }

  // ---- Settings / history / onboarding --------------------------------------

  /// `updateSettings(patch)` — pass a function that returns the changed copy:
  /// `store.updateSettings((s) => s.copyWith(theme: ThemePreference.dark))`.
  void updateSettings(AppSettings Function(AppSettings current) update) =>
      _applySettings(update(settings));

  /// Merges a (possibly partial) settings JSON pulled from the cloud.
  void mergeRemoteSettings(Map<String, dynamic> patch) =>
      _applySettings(settings.mergedWithJson(patch));

  void _applySettings(AppSettings next) {
    final muteChanged = next.mute != settings.mute;
    settings = next;
    // The Settings "Mute all alerts" switch must take effect immediately.
    // (In the RN app that switch never reached the alert system.)
    if (muteChanged) {
      isMuted = next.mute;
    }
    _persist();
    notifyListeners();
  }

  void clearHistory() {
    history = const [];
    _persist();
    notifyListeners();
  }

  /// Used by cloud sync (`useSessionStore.setState({history: merged})`).
  void replaceHistory(List<DriveSession> sessions) {
    history = List.unmodifiable(sessions.take(maxHistory));
    _persist();
    notifyListeners();
  }

  void setOnboardingComplete(bool v) {
    onboardingComplete = v;
    _persist();
    notifyListeners();
  }
}
