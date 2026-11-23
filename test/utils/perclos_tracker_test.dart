import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:driverguard/utils/perclos_tracker.dart';

void main() {
  group('PerclosTracker', () {
    test('is 0 with no samples', () {
      expect(PerclosTracker().getScore(), 0);
    });

    test('is the share of closed-eye samples', () {
      final t = PerclosTracker();
      t.addSample(0, 0.10, 0.25); // closed
      t.addSample(100, 0.40, 0.25); // open
      t.addSample(200, 0.20, 0.25); // closed
      t.addSample(300, 0.30, 0.25); // open
      expect(t.getScore(), 0.5);
    });

    test('threshold is strict: ear == threshold counts as open', () {
      final t = PerclosTracker()..addSample(0, 0.25, 0.25);
      expect(t.getScore(), 0);
    });

    test('drops samples older than the window (strictly older than cutoff)', () {
      final t = PerclosTracker(windowMs: 1000);
      t.addSample(0, 0.1, 0.25); // closed
      t.addSample(500, 0.5, 0.25); // open
      t.addSample(1000, 0.5, 0.25); // cutoff = 0 -> t=0 sample is kept
      expect(t.getScore(), closeTo(1 / 3, 1e-9));
      t.addSample(1200, 0.5, 0.25); // cutoff = 200 -> t=0 sample dropped
      expect(t.getScore(), 0);
    });

    test('reset clears everything', () {
      final t = PerclosTracker()..addSample(0, 0.1, 0.25);
      t.reset();
      expect(t.getScore(), 0);
    });

    test('running counter matches a naive recomputation (randomised)', () {
      final rng = Random(42);
      const windowMs = 30000;
      final tracker = PerclosTracker(windowMs: windowMs);
      final naive = <({int t, bool closed})>[];
      var now = 0;
      for (var i = 0; i < 2000; i++) {
        now += 20 + rng.nextInt(180);
        final ear = rng.nextDouble() * 0.5;
        tracker.addSample(now, ear, 0.25);
        naive.add((t: now, closed: ear < 0.25));
        naive.removeWhere((s) => s.t < now - windowMs);
        final expected = naive.where((s) => s.closed).length / naive.length;
        expect(tracker.getScore(), closeTo(expected, 1e-12));
      }
    });
  });

  group('BlinkRateCounter', () {
    test('counts one blink per closed -> open transition', () {
      final b = BlinkRateCounter();
      b.update(0, 0.4, 0.25); // open
      b.update(100, 0.1, 0.25); // closing
      expect(b.getBlinksPerMinute(), 0); // not a blink until the eye reopens
      b.update(200, 0.1, 0.25); // still closed
      b.update(300, 0.4, 0.25); // reopened -> blink
      expect(b.getBlinksPerMinute(), 1);
      b.update(400, 0.1, 0.25);
      b.update(500, 0.4, 0.25);
      expect(b.getBlinksPerMinute(), 2);
    });

    test('forgets blinks older than the window', () {
      final b = BlinkRateCounter(windowMs: 60000);
      b.update(0, 0.1, 0.25);
      b.update(1000, 0.4, 0.25); // blink at t=1000
      expect(b.getBlinksPerMinute(), 1);
      b.update(61001, 0.4, 0.25); // cutoff = 1001 -> blink expires
      expect(b.getBlinksPerMinute(), 0);
    });

    test('reset clears blinks and the closed state', () {
      final b = BlinkRateCounter();
      b.update(0, 0.1, 0.25);
      b.reset();
      b.update(10, 0.4, 0.25); // would have been a blink without reset
      expect(b.getBlinksPerMinute(), 0);
    });
  });

  group('computeRiskScore', () {
    test('PERCLOS component saturates at 0.3 (40 points)', () {
      expect(computeRiskScore(0.3, 15, 0, 0, 1), 40);
      expect(computeRiskScore(0.9, 15, 0, 0, 1), 40);
      expect(computeRiskScore(0.15, 15, 0, 0, 1), 20);
    });

    test('rounds to the nearest integer', () {
      // (0.1 / 0.3) * 40 = 13.33
      expect(computeRiskScore(0.1, 15, 0, 0, 1), 13);
    });

    test('abnormal blink rate adds 20 (above 30 or below 8)', () {
      expect(computeRiskScore(0, 31, 0, 0, 1), 20);
      expect(computeRiskScore(0, 5, 0, 0, 1), 20);
      expect(computeRiskScore(0, 30, 0, 0, 1), 0);
      expect(computeRiskScore(0, 8, 0, 0, 1), 0);
    });

    test('events: fatigue counts double and is normalised per minute', () {
      // (2 drowsy + 1 fatigue*2) = 4 weighted events over 2 min = 2/min -> 2*8
      expect(computeRiskScore(0, 15, 2, 1, 2), 16);
      // sessions shorter than a minute are treated as one minute
      expect(computeRiskScore(0, 15, 1, 0, 0.1), 8);
    });

    test('event rate is capped at 5 per minute (40 points)', () {
      expect(computeRiskScore(0, 15, 100, 100, 1), 40);
    });

    test('total is capped at 100', () {
      expect(computeRiskScore(0.6, 40, 50, 50, 1), 100);
    });
  });
}
