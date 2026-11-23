import 'drowsiness_event.dart';

/// A monitoring session (port of `Session` in `src/types/index.ts`; renamed to
/// `DriveSession` so it never clashes with Supabase's auth `Session` class —
/// the RN sync code used the same alias).
class DriveSession {
  const DriveSession({
    required this.id,
    required this.startedAt,
    required this.endedAt,
    required this.durationMs,
    required this.events,
    required this.averageBlinkRate,
    required this.averageEar,
    required this.maxPerclos,
    required this.riskScore,
  });

  final String id;

  /// Epoch milliseconds.
  final int startedAt;

  /// Epoch milliseconds, or null while the session is still running.
  final int? endedAt;
  final int durationMs;
  final List<DrowsinessEvent> events;
  final double averageBlinkRate;
  final double averageEar;
  final double maxPerclos;
  final int riskScore;

  DriveSession copyWith({
    int? endedAt,
    int? durationMs,
    List<DrowsinessEvent>? events,
    double? averageBlinkRate,
    double? averageEar,
    double? maxPerclos,
    int? riskScore,
  }) =>
      DriveSession(
        id: id,
        startedAt: startedAt,
        endedAt: endedAt ?? this.endedAt,
        durationMs: durationMs ?? this.durationMs,
        events: events ?? this.events,
        averageBlinkRate: averageBlinkRate ?? this.averageBlinkRate,
        averageEar: averageEar ?? this.averageEar,
        maxPerclos: maxPerclos ?? this.maxPerclos,
        riskScore: riskScore ?? this.riskScore,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'startedAt': startedAt,
        'endedAt': endedAt,
        'durationMs': durationMs,
        'events': events.map((e) => e.toJson()).toList(),
        'averageBlinkRate': averageBlinkRate,
        'averageEar': averageEar,
        'maxPerclos': maxPerclos,
        'riskScore': riskScore,
      };

  factory DriveSession.fromJson(Map<String, dynamic> j) => DriveSession(
        id: (j['id'] ?? '').toString(),
        startedAt: _asInt(j['startedAt']),
        endedAt: j['endedAt'] is num ? (j['endedAt'] as num).toInt() : null,
        durationMs: _asInt(j['durationMs']),
        events: _parseEvents(j['events']),
        averageBlinkRate: _asDouble(j['averageBlinkRate']),
        averageEar: _asDouble(j['averageEar']),
        maxPerclos: _asDouble(j['maxPerclos']),
        riskScore: _asInt(j['riskScore']),
      );
}

List<DrowsinessEvent> _parseEvents(Object? raw) {
  if (raw is! List) {
    return const [];
  }
  return [
    for (final e in raw)
      if (e is Map) DrowsinessEvent.fromJson(Map<String, dynamic>.from(e)),
  ];
}

int _asInt(Object? v) => v is num ? v.toInt() : 0;
double _asDouble(Object? v) => v is num ? v.toDouble() : 0;
