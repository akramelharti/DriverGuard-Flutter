import 'enums.dart';

/// A single drowsiness / fatigue event logged during a session
/// (port of `DrowsinessEvent` in `src/types/index.ts`).
class DrowsinessEvent {
  const DrowsinessEvent({
    required this.id,
    required this.timestamp,
    required this.type,
    required this.earValue,
    required this.perclosValue,
    required this.durationMs,
  });

  final String id;

  /// Epoch milliseconds.
  final int timestamp;
  final EventType type;
  final double earValue;
  final double perclosValue;
  final int durationMs;

  /// Same JSON keys as the React Native app / the Supabase `events` column.
  Map<String, dynamic> toJson() => {
        'id': id,
        'timestamp': timestamp,
        'type': type.wire,
        'earValue': earValue,
        'perclosValue': perclosValue,
        'durationMs': durationMs,
      };

  factory DrowsinessEvent.fromJson(Map<String, dynamic> j) => DrowsinessEvent(
        id: (j['id'] ?? '').toString(),
        timestamp: _asInt(j['timestamp']),
        type: EventType.fromWire(j['type'] is String ? j['type'] as String : null),
        earValue: _asDouble(j['earValue']),
        perclosValue: _asDouble(j['perclosValue']),
        durationMs: _asInt(j['durationMs']),
      );
}

int _asInt(Object? v) => v is num ? v.toInt() : 0;
double _asDouble(Object? v) => v is num ? v.toDouble() : 0;
