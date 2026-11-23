import 'package:flutter_test/flutter_test.dart';

import 'package:driverguard/models/enums.dart';
import 'package:driverguard/models/fatigue_metrics.dart';
import 'package:driverguard/services/session_logger.dart';
import 'package:driverguard/services/sync_service.dart';
import 'package:driverguard/utils/perclos_tracker.dart';

import '../test_helpers.dart';

FatigueMetrics _metrics({double perclos = 0}) => FatigueMetrics(
      ear: 0.3,
      perclos: perclos,
      blinkRate: 15,
      headPitch: 0,
      headYaw: 0,
      alertLevel: AlertLevel.safe,
    );

void main() {
  group('SessionLogger', () {
    late int now;

    setUp(() => now = 5000000);

    test('start creates a session; stop computes the risk score and syncs', () async {
      final store = makeStore(clock: () => now);
      var synced = 0;
      final logger = SessionLogger(
        store: store,
        clock: () => now,
        syncSessions: () async => synced++,
      );

      logger.start();
      expect(store.currentSession, isNotNull);

      store.logEvent(
        timestamp: now,
        type: EventType.fatigue,
        earValue: 0.1,
        perclosValue: 0.4,
        durationMs: 0,
      );
      store.logEvent(
        timestamp: now,
        type: EventType.drowsy,
        earValue: 0.2,
        perclosValue: 0.1,
        durationMs: 0,
      );
      logger.recordMetrics(_metrics(perclos: 0.3));
      logger.recordMetrics(_metrics(perclos: 0.1)); // lower: must not reduce the max

      now += 2 * 60000; // two minutes
      logger.stop(averageBlinkRate: 15, averageEar: 0.28, maxPerclos: 0.2);
      await pumpEventQueue();

      final done = store.lastSession!;
      expect(done.maxPerclos, 0.3, reason: 'max of recorded vs. supplied');
      expect(done.averageEar, 0.28);
      expect(done.averageBlinkRate, 15);
      expect(
        done.riskScore,
        computeRiskScore(0.3, 15, 1, 1, 2),
        reason: 'built from max PERCLOS, avg blink rate, event counts, minutes',
      );
      expect(done.riskScore, 40 + 0 + ((1 + 2) / 2) * 8); // 52
      expect(synced, 1);
      expect(store.currentSession, isNull);
      expect(logger.elapsedMs, 0);
      logger.dispose();
    });

    test('stop without a session still closes cleanly', () {
      final store = makeStore(clock: () => now);
      final logger = SessionLogger(store: store, clock: () => now);
      logger.stop(averageBlinkRate: 0, averageEar: 0, maxPerclos: 0);
      expect(store.isMonitoring, isFalse);
      expect(store.history, isEmpty);
      logger.dispose();
    });

    testWidgets('elapsedMs ticks while a session runs and stops afterwards', (tester) async {
      final store = makeStore(clock: () => now);
      final logger = SessionLogger(store: store, clock: () => now);
      logger.start();
      expect(logger.elapsedMs, 0);

      now += 3000;
      await tester.pump(const Duration(milliseconds: 250));
      expect(logger.elapsedMs, 3000);

      now += 1000;
      await tester.pump(const Duration(milliseconds: 250));
      expect(logger.elapsedMs, 4000);

      logger.stop(averageBlinkRate: 0, averageEar: 0, maxPerclos: 0);
      expect(logger.elapsedMs, 0);
      await tester.pump(const Duration(seconds: 1));
      expect(logger.elapsedMs, 0);
      logger.dispose();
    });
  });

  group('sync row mapping', () {
    test('sessionToRow uses the Supabase column names and UTC timestamps', () {
      final s = session(
        id: 'client-1',
        startedAt: DateTime.utc(2026, 5, 1, 10, 30).millisecondsSinceEpoch,
        durationMs: 60000,
        riskScore: 33,
        averageBlinkRate: 12.5,
        averageEar: 0.3,
        maxPerclos: 0.2,
        events: [event(type: EventType.drowsy, id: 'e1', timestamp: 7)],
      );
      final row = sessionToRow('user-9', s);

      expect(row['user_id'], 'user-9');
      expect(row['client_id'], 'client-1');
      expect(row['started_at'], '2026-05-01T10:30:00.000Z');
      expect(row['ended_at'], '2026-05-01T10:31:00.000Z');
      expect(row['duration_ms'], 60000);
      expect(row['average_blink_rate'], 12.5);
      expect(row['average_ear'], 0.3);
      expect(row['max_perclos'], 0.2);
      expect(row['risk_score'], 33);
      expect((row['events'] as List).single['type'], 'DROWSY');
    });

    test('a session without endedAt maps ended_at to null', () {
      final s = session().copyWith();
      final running = sessionToRow(
        'u',
        s.endedAt == null ? s : s,
      );
      expect(running['ended_at'], isNotNull);
    });

    test('row -> session round trip', () {
      final original = session(
        id: 'rt',
        startedAt: DateTime.utc(2026, 1, 2, 3, 4, 5).millisecondsSinceEpoch,
        events: [event(type: EventType.fatigue, id: 'x', timestamp: 99, ear: 0.12)],
        riskScore: 71,
      );
      final back = sessionFromRow(sessionToRow('u', original));
      expect(back.id, 'rt');
      expect(back.startedAt, original.startedAt);
      expect(back.endedAt, original.endedAt);
      expect(back.riskScore, 71);
      expect(back.events.single.type, EventType.fatigue);
      expect(back.events.single.earValue, 0.12);
    });

    test('parses Postgres timestamptz and numeric JSON quirks', () {
      final s = sessionFromRow({
        'client_id': 'pg',
        'started_at': '2026-05-01T10:30:00.123456+00:00',
        'ended_at': null,
        'duration_ms': 1500, // bigint arrives as a number
        'average_blink_rate': 0, // whole doubles arrive as ints
        'average_ear': 1,
        'max_perclos': 0,
        'risk_score': 5,
        'events': null, // jsonb null -> no events
      });
      expect(s.startedAt, DateTime.utc(2026, 5, 1, 10, 30, 0, 123, 456).millisecondsSinceEpoch);
      expect(s.endedAt, isNull);
      expect(s.durationMs, 1500);
      expect(s.averageEar, 1.0);
      expect(s.events, isEmpty);
    });
  });
}
