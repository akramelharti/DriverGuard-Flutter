import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../models/enums.dart';
import '../models/fatigue_metrics.dart';
import '../store/session_store.dart';
import '../utils/perclos_tracker.dart';

/// Port of `src/hooks/useSessionLogger.ts`.
///
/// Owns the elapsed-time ticker and turns the running totals into a final
/// [computeRiskScore] when the session ends.
class SessionLogger extends ChangeNotifier {
  SessionLogger({
    required this._store,
    this._syncSessions,
    int Function()? clock,
  }) : _now = clock ?? _systemNow;

  static int _systemNow() => DateTime.now().millisecondsSinceEpoch;

  final SessionStore _store;
  final Future<void> Function()? _syncSessions;
  final int Function() _now;

  Timer? _tick;
  double _maxPerclos = 0;

  /// Milliseconds since the current session started (0 when none).
  int elapsedMs = 0;

  /// Begins a new session in the store and starts the 250 ms ticker.
  void start() {
    _maxPerclos = 0;
    _store.startSession();
    _startTicking();
  }

  void recordMetrics(FatigueMetrics m) {
    if (m.perclos > _maxPerclos) {
      _maxPerclos = m.perclos;
    }
  }

  /// Ends the session: computes the risk score, stores it in history and
  /// pushes it to the cloud (best effort).
  void stop({
    required double averageBlinkRate,
    required double averageEar,
    required double maxPerclos,
  }) {
    final session = _store.currentSession;
    if (session == null) {
      _store.endSession(
        averageBlinkRate: averageBlinkRate,
        averageEar: averageEar,
        maxPerclos: maxPerclos,
        riskScore: 0,
      );
    } else {
      final minutes = (_now() - session.startedAt) / 60000;
      final drowsy =
          session.events.where((e) => e.type == EventType.drowsy).length;
      final fatigue =
          session.events.where((e) => e.type == EventType.fatigue).length;
      final peak = math.max(maxPerclos, _maxPerclos);
      final riskScore = computeRiskScore(
        peak,
        averageBlinkRate,
        drowsy,
        fatigue,
        minutes,
      );
      _store.endSession(
        averageBlinkRate: averageBlinkRate,
        averageEar: averageEar,
        maxPerclos: peak,
        riskScore: riskScore,
      );
    }
    final sync = _syncSessions;
    if (sync != null) {
      unawaited(sync().catchError((Object _) {}));
    }
    _stopTicking();
    elapsedMs = 0;
    notifyListeners();
  }

  void _startTicking() {
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(milliseconds: 250), (_) {
      final current = _store.currentSession;
      if (current == null) {
        _stopTicking();
        if (elapsedMs != 0) {
          elapsedMs = 0;
          notifyListeners();
        }
        return;
      }
      elapsedMs = _now() - current.startedAt;
      notifyListeners();
    });
  }

  void _stopTicking() {
    _tick?.cancel();
    _tick = null;
  }

  @override
  void dispose() {
    _stopTicking();
    super.dispose();
  }
}
