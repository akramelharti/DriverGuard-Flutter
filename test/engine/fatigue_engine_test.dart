import 'package:flutter_test/flutter_test.dart';

import 'package:driverguard/engine/fatigue_engine.dart';
import 'package:driverguard/models/enums.dart';
import 'package:driverguard/models/fatigue_metrics.dart';
import 'package:driverguard/store/session_store.dart';

import '../test_helpers.dart';

const _open = FrameInput(faceDetected: true, ear: 0.5);
const _closed = FrameInput(faceDetected: true, ear: 0.1);
const _noFace = FrameInput(faceDetected: false, ear: 0);

void main() {
  late int now;
  late SessionStore store;
  late FatigueEngine engine;

  void feed(FrameInput frame, {int times = 1, int stepMs = 100}) {
    for (var i = 0; i < times; i++) {
      now += stepMs;
      engine.consume(frame);
    }
  }

  setUp(() {
    now = 1000000;
    store = makeStore(clock: () => now)..startSession();
    engine = FatigueEngine(store: store, clock: () => now);
  });

  List<EventType> events() => store.currentSession!.events.map((e) => e.type).toList();

  test('starts SAFE with the initial metrics', () {
    expect(engine.metrics.alertLevel, AlertLevel.safe);
    expect(engine.metrics.ear, 1);
    expect(engine.faceLost, isFalse);
    expect(engine.averageEar, 0);
  });

  group('face handling', () {
    test('a frame without a face flags faceLost and keeps the metrics', () {
      feed(_open);
      final before = engine.metrics;
      var calls = 0;
      engine.onMetrics = (_) => calls++;

      feed(_noFace);
      expect(engine.faceLost, isTrue);
      expect(identical(engine.metrics, before), isTrue);
      expect(calls, 0, reason: 'no metrics update when no face');

      feed(_open);
      expect(engine.faceLost, isFalse);
      expect(calls, 1);
    });

    test('a frame with a face but no EAR also counts as face lost', () {
      engine.consume(const FrameInput(faceDetected: true));
      expect(engine.faceLost, isTrue);
    });

    test('pitch and yaw are passed through (default 0)', () {
      feed(const FrameInput(faceDetected: true, ear: 0.5, pitch: 12.5, yaw: -3));
      expect(engine.metrics.headPitch, 12.5);
      expect(engine.metrics.headYaw, -3);
      feed(_open);
      expect(engine.metrics.headPitch, 0);
    });
  });

  group('alert levels (MEDIUM: ear < 0.25, PERCLOS > 15%, 48 frames)', () {
    test('open eyes stay SAFE with 0% PERCLOS', () {
      feed(_open, times: 100);
      expect(engine.metrics.alertLevel, AlertLevel.safe);
      expect(engine.metrics.perclos, 0);
      expect(events(), isEmpty);
    });

    test('sustained closed eyes -> DANGER and one FATIGUE event per 5 s', () {
      feed(_closed); // perclos = 100% > 15%
      expect(engine.metrics.alertLevel, AlertLevel.danger);
      expect(events(), [EventType.fatigue]);

      feed(_closed, times: 40); // 4 s later: still within the 5 s gap
      expect(events(), [EventType.fatigue]);

      feed(_closed, times: 15); // > 5 s after the first
      expect(events(), [EventType.fatigue, EventType.fatigue]);
    });

    test('a long closure after a long open period is WARNING (DROWSY once)', () {
      // 400 open frames @50 ms = 20 s of history, then closed frames.
      feed(_open, times: 400, stepMs: 50);
      // PERCLOS after k closed frames = k / (400 + k); stays <= 15% up to k = 70.
      feed(_closed, times: 47, stepMs: 50);
      expect(engine.metrics.alertLevel, AlertLevel.safe, reason: '47 < 48 frames');
      expect(events(), isEmpty);

      feed(_closed, stepMs: 50); // 48th consecutive closed frame
      expect(engine.metrics.alertLevel, AlertLevel.warning);
      expect(events(), [EventType.drowsy]);
      expect(store.currentSession!.events.single.durationMs, greaterThan(0));

      feed(_closed, times: 5, stepMs: 50); // still warning, no second event
      expect(engine.metrics.alertLevel, AlertLevel.warning);
      expect(events(), [EventType.drowsy]);
    });

    test('reopening the eyes resets the drowsy streak', () {
      feed(_open, times: 400, stepMs: 50);
      feed(_closed, times: 30, stepMs: 50);
      expect(engine.drowsyStreakMs, greaterThan(0));
      feed(_open, stepMs: 50);
      expect(engine.drowsyStreakMs, 0);
      feed(_closed, times: 30, stepMs: 50);
      expect(engine.metrics.alertLevel, AlertLevel.safe,
          reason: 'streak restarted, 30 < 48');
    });

    test('HIGH sensitivity trips earlier than LOW', () {
      List<AlertLevel> run(Sensitivity sensitivity) {
        final s = makeStore(clock: () => now)..startSession();
        s.updateSettings((x) => x.copyWith(sensitivity: sensitivity));
        final e = FatigueEngine(store: s, clock: () => now);
        final levels = <AlertLevel>[];
        // 0.27: closed for HIGH (< 0.28), open for MEDIUM / LOW.
        for (var i = 0; i < 20; i++) {
          now += 100;
          e.consume(const FrameInput(faceDetected: true, ear: 0.27));
          levels.add(e.metrics.alertLevel);
        }
        return levels;
      }

      expect(run(Sensitivity.high).last, AlertLevel.danger);
      expect(run(Sensitivity.low).last, AlertLevel.safe);
    });

    test('the sensitivity is read live from the store', () {
      feed(const FrameInput(faceDetected: true, ear: 0.27), times: 5);
      expect(engine.metrics.alertLevel, AlertLevel.safe);
      store.updateSettings((x) => x.copyWith(sensitivity: Sensitivity.high));
      feed(const FrameInput(faceDetected: true, ear: 0.27));
      expect(engine.metrics.alertLevel, AlertLevel.danger);
    });
  });

  group('blink rate and averages', () {
    test('counts closed -> open transitions', () {
      feed(_open);
      feed(_closed);
      feed(_open);
      feed(_closed);
      feed(_open);
      expect(engine.metrics.blinkRate, 2);
    });

    test('averageEar is the mean over analysed frames', () {
      feed(const FrameInput(faceDetected: true, ear: 0.2));
      feed(const FrameInput(faceDetected: true, ear: 0.4));
      expect(engine.averageEar, closeTo(0.3, 1e-9));
    });

    test('onMetrics fires once per analysed frame with the new metrics', () {
      final seen = <FatigueMetrics>[];
      engine.onMetrics = seen.add;
      feed(_open, times: 3);
      expect(seen.length, 3);
      expect(identical(seen.last, engine.metrics), isTrue);
    });
  });

  group('errors and reset', () {
    test('reportError sets / clears the banner and notifies only on change', () {
      var notified = 0;
      engine.addListener(() => notified++);
      engine.reportError('camera failed');
      expect(engine.detectError, 'camera failed');
      engine.reportError('camera failed');
      expect(notified, 1);
      engine.reportError(null);
      expect(engine.detectError, isNull);
      expect(notified, 2);
    });

    test('a successfully analysed frame clears the error', () {
      engine.reportError('boom');
      feed(_open);
      expect(engine.detectError, isNull);
    });

    test('reset restores the initial state', () {
      feed(_closed, times: 10);
      engine.reportError('x');
      engine.reset();
      expect(engine.metrics.alertLevel, AlertLevel.safe);
      expect(engine.metrics.perclos, 0);
      expect(engine.averageEar, 0);
      expect(engine.drowsyStreakMs, 0);
      expect(engine.faceLost, isFalse);
      expect(engine.detectError, isNull);
      feed(_open);
      expect(engine.metrics.blinkRate, 0);
    });
  });
}
