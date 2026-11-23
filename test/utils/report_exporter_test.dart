import 'package:flutter_test/flutter_test.dart';

import 'package:driverguard/models/enums.dart';
import 'package:driverguard/utils/format_time.dart';
import 'package:driverguard/utils/report_exporter.dart';

import '../test_helpers.dart';

void main() {
  group('buildReportHtml', () {
    final started = DateTime(2026, 5, 1, 10, 0, 0).millisecondsSinceEpoch;

    test('renders the summary and an event row per event', () {
      final html = buildReportHtml(
        session(
          id: 'abc-123',
          startedAt: started,
          durationMs: 125000,
          riskScore: 75,
          averageBlinkRate: 12.34,
          averageEar: 0.3141,
          maxPerclos: 0.256,
          events: [
            event(
              type: EventType.fatigue,
              timestamp: started + 5000,
              ear: 0.12345,
              perclos: 0.2,
              durationMs: 0,
            ),
            event(
              type: EventType.drowsy,
              timestamp: started + 9000,
              ear: 0.2,
              perclos: 0.1,
              durationMs: 4800,
            ),
          ],
        ),
      );

      expect(html, contains('DRIVERGUARD :: SESSION REPORT'));
      expect(html, contains('Session ID: abc-123'));
      expect(html, contains('Duration: 00:02:05'));
      expect(html, contains('75 / 100'));
      expect(html, contains('risk-high'));
      expect(html, contains('#FF2D2D'));
      expect(html, contains('12.3 bpm'));
      expect(html, contains('0.314'));
      expect(html, contains('25.6%'));
      expect(html, contains('<div class="value">1 / 1</div>')); // drowsy / fatigue
      expect(html, contains('<td class="danger">FATIGUE</td>'));
      expect(html, contains('<td class="warning">DROWSY</td>'));
      expect(html, contains('<td>0.123</td>'));
      expect(html, contains(formatTimestamp(started + 5000)));
      expect(html, contains('00:00:04')); // drowsy event duration
      expect(html, isNot(contains('No events recorded.')));
    });

    test('shows a placeholder row when there are no events', () {
      final html = buildReportHtml(session(startedAt: started));
      expect(html, contains('No events recorded.'));
      expect(html, contains('<div class="value">0</div>')); // total events
    });

    test('risk class / colour follow the 30 / 60 thresholds', () {
      String riskOf(int score) =>
          buildReportHtml(session(riskScore: score, startedAt: started));

      expect(riskOf(61), allOf(contains('risk-high'), contains('#FF2D2D')));
      expect(riskOf(60), allOf(contains('risk-mid'), contains('#FFAA00')));
      expect(riskOf(31), allOf(contains('risk-mid'), contains('#FFAA00')));
      expect(riskOf(30), allOf(contains('risk-low'), contains('#00FF88')));
    });
  });
}
