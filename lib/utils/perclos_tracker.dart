import 'dart:collection';
import 'dart:math' as math;

/// Port of `src/utils/perclosTracker.ts`.

/// PERCLOS — percentage of time the eyes are closed over a rolling window.
/// The classic measure of drowsiness from Wierwille (1994). Window of 30 s,
/// threshold typically EAR < 0.25 or below 80% of the open-eye baseline.
class PerclosTracker {
  PerclosTracker({this.windowMs = 30000});

  final int windowMs;
  final Queue<({int timestamp, bool closed})> _samples = Queue();
  int _closedCount = 0;

  void addSample(int timestamp, double ear, double threshold) {
    final closed = ear < threshold;
    _samples.add((timestamp: timestamp, closed: closed));
    if (closed) {
      _closedCount++;
    }
    _prune(timestamp);
  }

  /// Fraction (0..1) of samples in the window with the eyes closed.
  double getScore() {
    if (_samples.isEmpty) {
      return 0;
    }
    return _closedCount / _samples.length;
  }

  void reset() {
    _samples.clear();
    _closedCount = 0;
  }

  void _prune(int now) {
    final cutoff = now - windowMs;
    while (_samples.isNotEmpty && _samples.first.timestamp < cutoff) {
      final removed = _samples.removeFirst();
      if (removed.closed) {
        _closedCount--;
      }
    }
  }
}

/// Blink rate detector — counts the closed-then-open transitions of EAR
/// crossing the threshold within the last minute.
class BlinkRateCounter {
  BlinkRateCounter({this.windowMs = 60000});

  final int windowMs;
  final Queue<int> _blinkTimestamps = Queue();
  bool _eyesClosed = false;

  void update(int timestamp, double ear, double threshold) {
    final closed = ear < threshold;
    if (closed && !_eyesClosed) {
      _eyesClosed = true;
    } else if (!closed && _eyesClosed) {
      _eyesClosed = false;
      _blinkTimestamps.add(timestamp);
    }
    _prune(timestamp);
  }

  int getBlinksPerMinute() => _blinkTimestamps.length;

  void reset() {
    _blinkTimestamps.clear();
    _eyesClosed = false;
  }

  void _prune(int now) {
    final cutoff = now - windowMs;
    while (_blinkTimestamps.isNotEmpty && _blinkTimestamps.first < cutoff) {
      _blinkTimestamps.removeFirst();
    }
  }
}

/// Overall fatigue risk (0..100) for a whole session.
int computeRiskScore(
  double perclos,
  double blinkRate,
  int drowsyEventCount,
  int fatigueEventCount,
  double sessionMinutes,
) {
  final perclosComponent = math.min(perclos / 0.3, 1) * 40;
  final blinkComponent = (blinkRate > 30 || blinkRate < 8) ? 20 : 0;
  final eventComponent = math.min(
        (drowsyEventCount + fatigueEventCount * 2) /
            math.max(sessionMinutes, 1),
        5,
      ) *
      8;

  return math.min(perclosComponent + blinkComponent + eventComponent, 100)
      .round();
}
