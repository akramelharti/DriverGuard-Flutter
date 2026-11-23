import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/app_settings.dart';
import '../models/drive_session.dart';
import '../models/drowsiness_event.dart';
import '../store/session_store.dart';

/// Port of `src/lib/sync.ts`.
///
/// Local-first cloud sync: sessions go to the `sessions` table (idempotent
/// upsert on `(user_id, client_id)`), settings to `user_settings`. Only metrics
/// and events are stored — never any camera frame, image, or video.

/// DriveSession -> `sessions` row (`toRow` in sync.ts).
Map<String, dynamic> sessionToRow(String userId, DriveSession s) => {
      'user_id': userId,
      'client_id': s.id,
      'started_at': _iso(s.startedAt),
      'ended_at': s.endedAt == null ? null : _iso(s.endedAt!),
      'duration_ms': s.durationMs,
      'average_blink_rate': s.averageBlinkRate,
      'average_ear': s.averageEar,
      'max_perclos': s.maxPerclos,
      'risk_score': s.riskScore,
      'events': s.events.map((e) => e.toJson()).toList(),
    };

/// `sessions` row -> DriveSession (`fromRow` in sync.ts).
DriveSession sessionFromRow(Map<String, dynamic> r) {
  final rawEvents = r['events'];
  return DriveSession(
    id: r['client_id'] as String,
    startedAt: DateTime.parse(r['started_at'] as String).millisecondsSinceEpoch,
    endedAt: r['ended_at'] == null
        ? null
        : DateTime.parse(r['ended_at'] as String).millisecondsSinceEpoch,
    durationMs: (r['duration_ms'] as num).toInt(),
    averageBlinkRate: (r['average_blink_rate'] as num).toDouble(),
    averageEar: (r['average_ear'] as num).toDouble(),
    maxPerclos: (r['max_perclos'] as num).toDouble(),
    riskScore: (r['risk_score'] as num).toInt(),
    events: [
      if (rawEvents is List)
        for (final e in rawEvents)
          if (e is Map) DrowsinessEvent.fromJson(Map<String, dynamic>.from(e)),
    ],
  );
}

String _iso(int ms) =>
    DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).toIso8601String();

class SyncService {
  SyncService({required this._client, required this._store}) {
    _prevSettings = _store.settings;
    _prevHistory = _store.history;
    _store.addListener(_onStoreChanged);
  }

  /// Debounce for the auto-push subscriptions (800 ms in the RN app).
  static const Duration debounce = Duration(milliseconds: 800);

  final SupabaseClient _client;
  final SessionStore _store;

  // While true, a change came FROM the cloud — don't echo it back.
  bool _applyingRemoteSessions = false;
  bool _applyingRemoteSettings = false;

  late AppSettings _prevSettings;
  late List<DriveSession> _prevHistory;
  Timer? _settingsTimer;
  Timer? _sessionsTimer;

  String? get _userId => _client.auth.currentSession?.user.id;

  void _warn(String what, Object error) {
    if (kDebugMode) {
      debugPrint('[DriverGuard] $what failed: $error');
    }
  }

  /// Upserts every locally-stored session to the cloud `sessions` table.
  Future<void> syncAllSessions() async {
    final userId = _userId;
    if (userId == null) {
      return;
    }
    final history = _store.history;
    if (history.isEmpty) {
      return;
    }
    try {
      await _client
          .from('sessions')
          .upsert(
            history.map((s) => sessionToRow(userId, s)).toList(),
            onConflict: 'user_id,client_id',
          );
    } catch (e) {
      _warn('session sync', e);
    }
  }

  /// Pulls the user's cloud sessions into local history (merged with any
  /// local-only ones), then pushes the merged set back up. This restores
  /// history after the app's data is cleared or on a new device.
  Future<void> pullSessions() async {
    final userId = _userId;
    if (userId == null) {
      return;
    }
    final List<Map<String, dynamic>> data;
    try {
      data = await _client
          .from('sessions')
          .select()
          .eq('user_id', userId)
          .order('started_at', ascending: false);
    } catch (e) {
      _warn('session pull', e);
      return;
    }

    final remote = <DriveSession>[];
    for (final row in data) {
      try {
        remote.add(sessionFromRow(row));
      } catch (e) {
        _warn('session row parse', e);
      }
    }

    // Local first so any not-yet-synced local sessions win; then add
    // remote-only ones.
    final byId = <String, DriveSession>{};
    for (final s in _store.history) {
      byId[s.id] = s;
    }
    for (final s in remote) {
      byId.putIfAbsent(s.id, () => s);
    }
    final merged = byId.values.toList()
      ..sort((a, b) => b.startedAt.compareTo(a.startedAt));

    _applyingRemoteSessions = true;
    try {
      _store.replaceHistory(merged.take(SessionStore.maxHistory).toList());
    } finally {
      _applyingRemoteSessions = false;
    }

    // Push the merged set up so local-only sessions reach the cloud too.
    await syncAllSessions();
  }

  /// Pushes the user's app settings to the cloud `user_settings` row.
  Future<void> pushSettings() async {
    if (_applyingRemoteSettings) {
      return;
    }
    final userId = _userId;
    if (userId == null) {
      return;
    }
    try {
      await _client.from('user_settings').upsert(
        {
          'user_id': userId,
          'settings': _store.settings.toJson(),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        },
        onConflict: 'user_id',
      );
    } catch (e) {
      _warn('settings push', e);
    }
  }

  /// Pulls cloud settings into the local store on login (or seeds the cloud
  /// with the local settings if none exist yet).
  Future<void> pullSettings() async {
    final userId = _userId;
    if (userId == null) {
      return;
    }
    final Map<String, dynamic>? data;
    try {
      data = await _client
          .from('user_settings')
          .select('settings')
          .eq('user_id', userId)
          .maybeSingle();
    } catch (e) {
      _warn('settings pull', e);
      return;
    }
    final remote = data?['settings'];
    if (remote is Map) {
      _applyingRemoteSettings = true;
      try {
        _store.mergeRemoteSettings(Map<String, dynamic>.from(remote));
      } finally {
        _applyingRemoteSettings = false;
      }
    } else {
      // First login on this account -> seed the cloud with local settings.
      await pushSettings();
    }
  }

  /// On login: pull cloud settings + sessions, then push local-only ones up.
  Future<void> onSignedIn() async {
    await pullSettings();
    await pullSessions();
  }

  // Auto-push (debounced) whenever settings / history change locally.
  void _onStoreChanged() {
    if (!identical(_store.settings, _prevSettings)) {
      _prevSettings = _store.settings;
      if (!_applyingRemoteSettings) {
        _settingsTimer?.cancel();
        _settingsTimer = Timer(debounce, () => unawaited(pushSettings()));
      }
    }
    if (!identical(_store.history, _prevHistory)) {
      _prevHistory = _store.history;
      if (!_applyingRemoteSessions) {
        _sessionsTimer?.cancel();
        _sessionsTimer = Timer(debounce, () => unawaited(syncAllSessions()));
      }
    }
  }

  void dispose() {
    _store.removeListener(_onStoreChanged);
    _settingsTimer?.cancel();
    _sessionsTimer?.cancel();
  }
}
